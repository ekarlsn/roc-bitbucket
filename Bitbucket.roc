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

import http.Request

Bitbucket := {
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

	Urls := [].{
    	## URL for the first page of the "list pull requests" endpoint.
    	list_pull_requests : Bitbucket -> Str
    	list_pull_requests = |config|
    		"${config.bitbucket_api}/2.0/repositories/${config.workspace}/${config.repo_slug}/pullrequests?state=OPEN"

    	## URL for the "get repository" endpoint.
    	repository : Bitbucket -> Str
    	repository = |config|
    		"${config.bitbucket_api}/2.0/repositories/${config.workspace}/${config.repo_slug}"

	}

	Endpoint := [].{
		Repository := [].{
			encode_request : Bitbucket -> Request
			encode_request = |config|
				Request.from_method(GET).with_uri(Bitbucket.Urls.repository(config))

			## Decode a repository from a JSON response body.
			decode_response : List(U8) -> Try(Bitbucket.Repository, DecodeErr(_))
			decode_response = |bytes| {
				body = Str.from_utf8(bytes) ? |_| BadBody

				repo : Bitbucket.Repository
				repo = Json.parse(body) ? JsonErr

				Ok(repo)
			}
		}

		ListPullRequests := [].{

			## Build the request for a page of pull requests, use the `next`
			## URL on a previously-decoded `PullRequestPage`.
			encode_request : Bitbucket, [FirstPage, NextPage(Str)] -> Request
			encode_request = |config, cursor| match cursor {
				FirstPage => Request.from_method(GET).with_uri(Bitbucket.Urls.list_pull_requests(config))
				NextPage(url) => Request.from_method(GET).with_uri(url)
			}

			## Decode a page of pull requests from a JSON response body.
			decode_response : List(U8) -> Try(Bitbucket.PullRequestPage, DecodeErr(_))
			decode_response = |bytes| {
				body = Str.from_utf8(bytes) ? |_| BadBody

				page : Bitbucket.PullRequestPage
				page = Json.parse(body) ? JsonErr

				Ok(page)
			}
		}
	}
}
