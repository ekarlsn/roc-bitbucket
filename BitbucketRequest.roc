## Build `http.Request` values for Bitbucket Cloud's REST API endpoints.
##
## Unlike `BitbucketClient`, this module performs no I/O itself: it only
## builds a `Request` for each endpoint, and leaves sending it — and reading
## the resulting response body — to the caller. Decode a response body with
## the matching `BitbucketConfig.decode_*` helper once you have it.
##
## In a basic-cli app this will usually look like:
##
## ```roc
## request = BitbucketRequest.repository_request(config)
## response = Http.send!(request, {}) ? |err| SendFailed(err)
## repo = BitbucketConfig.decode_repository(response.body()) ? |err| DecodeFailed(err)
## ```
##
## If you'd rather not build and send requests yourself, see
## `BitbucketClient` for a client that does both.
import http.Request
import BitbucketConfig

BitbucketRequest :: [].{

	## Build the request for the first page of the "list pull requests" endpoint.
	open_pull_requests_request : BitbucketConfig.BitbucketConfig -> Request.Request
	open_pull_requests_request = |config|
		Request.from_method(GET).with_uri(BitbucketConfig.open_pull_requests_url(config))

	## Build the request for a later page of pull requests, from the `next`
	## URL on a previously-decoded `PullRequestPage`.
	pull_requests_page_request : Str -> Request.Request
	pull_requests_page_request = |next_url|
		Request.from_method(GET).with_uri(next_url)

	## Build the request for the "get repository" endpoint.
	repository_request : BitbucketConfig.BitbucketConfig -> Request.Request
	repository_request = |config|
		Request.from_method(GET).with_uri(BitbucketConfig.repository_url(config))
}
