## Shared configuration and response types for Bitbucket Cloud's REST API.
##
## This module only needs `Str`/`List`/`Try` and Roc's builtin JSON decoder,
## so it's safe to depend on from a platform-agnostic package. It's shared by
## two different usage styles, each in their own module:
##
## - `BitbucketClient` wraps a `BitbucketConfig` and a caller-supplied
##   `http_get` function into a reusable client that fetches and decodes
##   responses itself.
## - `BitbucketRequest` builds `http.Request` values for the same endpoints,
##   from a `BitbucketConfig`, and leaves sending them (and decoding the
##   response body) to the caller.
BitbucketConfig := {
	bitbucket_api : Str,
	workspace : Str,
	repo_slug : Str,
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

	## Everything that can go wrong decoding a response body: it not being
	## UTF-8, or it not being the JSON this module expected.
	DecodeErr(json_err) : [BadBody, JsonErr(json_err)]

	## URL for the first page of the "list pull requests" endpoint.
	open_pull_requests_url : BitbucketConfig -> Str
	open_pull_requests_url = |config|
		"${config.bitbucket_api}/2.0/repositories/${config.workspace}/${config.repo_slug}/pullrequests?state=OPEN"

	## URL for the "get repository" endpoint.
	repository_url : BitbucketConfig -> Str
	repository_url = |config|
		"${config.bitbucket_api}/2.0/repositories/${config.workspace}/${config.repo_slug}"

	## Decode a page of pull requests from a JSON response body.
	decode_pull_request_page : List(U8) -> Try(PullRequestPage, DecodeErr(_))
	decode_pull_request_page = |bytes| {
		body = Str.from_utf8(bytes) ? |_| BadBody

		page : PullRequestPage
		page = Json.parse(body) ? JsonErr

		Ok(page)
	}

	## Decode a repository from a JSON response body.
	decode_repository : List(U8) -> Try(Repository, DecodeErr(_))
	decode_repository = |bytes| {
		body = Str.from_utf8(bytes) ? |_| BadBody

		repo : Repository
		repo = Json.parse(body) ? JsonErr

		Ok(repo)
	}
}
