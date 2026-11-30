## A small, reusable client for Bitbucket Cloud's REST API.
##
## A `BitbucketClient` value carries just enough configuration (a
## `BitbucketConfig` and a caller-supplied `http_get` function) to call a
## handful of endpoints, without depending on any platform or HTTP client
## package itself — it only needs `Str`/`List`/`Try` and Roc's builtin JSON
## decoder, which are always available. That keeps it safe to publish as a
## standalone, platform-agnostic package.
##
## `http_get` only has to perform a GET request and hand back the raw
## response body as bytes; this module takes care of building each
## endpoint's URL and decoding its JSON response. In a basic-cli app it will
## usually look like:
##
## ```roc
## http_get = |url_str| {
##     response = Http.send!(Request.from_method(GET).with_uri(url_str), {}) ? |err| SendFailed(err)
##     Ok(response.body())
## }
## ```
##
## If you'd rather build `http.Request` values yourself and send them with
## whatever HTTP client you like, see `BitbucketRequest` instead.
import BitbucketConfig

BitbucketClient(err) := {
	config : BitbucketConfig.BitbucketConfig,
	http_get : (Str => Try(List(U8), err)),
}.{

	## Everything that can go wrong calling an endpoint: the caller's own
	## `http_get` failing, or the response body not decoding as expected.
	BitbucketErr(err, json_err) : [FetchErr(err), BadBody, JsonErr(json_err)]

	## Fetch every open pull request for the configured repository, following
	## pagination until there are no pages left.
	fetch_open_pull_requests! : BitbucketClient(err) => Try(List(BitbucketConfig.PullRequest), BitbucketErr(err, _))
	fetch_open_pull_requests! = |client|
		fetch_pages!(client, BitbucketConfig.open_pull_requests_url(client.config))

	## Fetch basic information about the configured repository.
	##
	## This hits a different endpoint than [fetch_open_pull_requests!] and
	## returns a single decoded value rather than a paginated list, to show
	## how the same `http_get`-bytes-then-decode recipe generalizes across
	## endpoints.
	get_repository! : BitbucketClient(err) => Try(BitbucketConfig.Repository, BitbucketErr(err, _))
	get_repository! = |client| {
		http_get = client.http_get
		bytes = http_get(BitbucketConfig.repository_url(client.config)) ? FetchErr
		repo = BitbucketConfig.decode_repository(bytes)?

		Ok(repo)
	}

	fetch_pages! : BitbucketClient(err), Str => Try(List(BitbucketConfig.PullRequest), BitbucketErr(err, _))
	fetch_pages! = |client, url| {
		http_get = client.http_get
		bytes = http_get(url) ? FetchErr
		page = BitbucketConfig.decode_pull_request_page(bytes)?

		match page.next {
			Err(Missing) => Ok(page.values)
			Ok(next_url) => {
				rest = fetch_pages!(client, next_url)?

				Ok(List.concat(page.values, rest))
			}
		}
	}
}
