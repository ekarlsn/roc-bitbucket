## A small client for Bitbucket Cloud's REST API.
##
## A `Bitbucket` value carries just enough configuration (the API root, the
## repo location, and a caller-supplied `http_get` function) to call a
## handful of endpoints, without this module depending on any platform or
## HTTP client package — it only needs `Str`/`List`/`Try` and Roc's builtin
## JSON decoder, which are always available. That keeps it safe to publish
## as a standalone, platform-agnostic package.
##
## `http_get` only has to perform a GET request and hand back the raw
## response body as bytes; this module takes care of building each
## endpoint's URL and decoding its JSON response. In a basic-cli app it will
## usually look like:
##
## ```roc
## http_get = |url_str| {
##     url = Url.parse(url_str) ? |err| InvalidUrl(err)
##     response = Http.send!(Request.from_method(GET).with_uri(Url.to_str(url)), {}) ? |err| SendFailed(err)
##     Ok(response.body())
## }
## ```
Bitbucket(err) := {
	bitbucket_api : Str,
	workspace : Str,
	repo_slug : Str,
	http_get : (Str => Try(List(U8), err)),
}.{
	PullRequest : {
		id : U64,
		title : Str,
		author : { display_name : Str },
		links : { html : { href : Str } },
	}

	## One page of results from the "list pull requests" endpoint.
	## `next` holds the URL of the following page, when there is one.
	PullRequestPage : {
		values : List(PullRequest),
		next : Try(Str, [Missing]),
	}

	## Basic information about a repository, from the "get repository" endpoint.
	Repository : {
		name : Str,
		full_name : Str,
		is_private : Bool,
	}

	## Everything that can go wrong calling an endpoint: the caller's own
	## `http_get` failing, the response body not being UTF-8, or it not being
	## the JSON this module expected.
	BitbucketErr(err, json_err) : [FetchErr(err), BadBody, JsonErr(json_err)]

	## Fetch every open pull request for the configured repository, following
	## pagination until there are no pages left.
	fetch_open_pull_requests! : Bitbucket(err) => Try(List(PullRequest), BitbucketErr(err, _))
	fetch_open_pull_requests! = |bb|
		fetch_pages!(bb, open_pull_requests_url(bb.bitbucket_api, bb.workspace, bb.repo_slug))

	## Fetch basic information about the configured repository.
	##
	## This hits a different endpoint than [fetch_open_pull_requests!] and
	## returns a single decoded value rather than a paginated list, to show
	## how the same `http_get`-bytes-then-decode recipe generalizes across
	## endpoints.
	get_repository! : Bitbucket(err) => Try(Repository, BitbucketErr(err, _))
	get_repository! = |bb| {
		body = fetch_body!(bb.http_get, "${bb.bitbucket_api}/2.0/repositories/${bb.workspace}/${bb.repo_slug}")?

		repo : Repository
		repo = Json.parse(body) ? JsonErr

		Ok(repo)
	}

	open_pull_requests_url : Str, Str, Str -> Str
	open_pull_requests_url = |base, workspace, repo_slug|
		"${base}/2.0/repositories/${workspace}/${repo_slug}/pullrequests?state=OPEN"

	fetch_pages! : Bitbucket(err), Str => Try(List(PullRequest), BitbucketErr(err, _))
	fetch_pages! = |bb, url| {
		body = fetch_body!(bb.http_get, url)?

		page : PullRequestPage
		page = Json.parse(body) ? JsonErr

		match page.next {
			Err(Missing) => Ok(page.values)
			Ok(next_url) => {
				rest = fetch_pages!(bb, next_url)?

				Ok(List.concat(page.values, rest))
			}
		}
	}

	## Fetch raw bytes from `url` via `http_get` and decode them as UTF-8.
	## Shared by every endpoint in this module; each endpoint still does its
	## own `Json.parse` so the decoded type can vary per endpoint.
	fetch_body! : (Str => Try(List(U8), err)), Str => Try(Str, BitbucketErr(err, _))
	fetch_body! = |http_get, url| {
		bytes = http_get(url) ? FetchErr
		body = Str.from_utf8(bytes) ? |_| BadBody

		Ok(body)
	}
}
