## API for Bitbucket Cloud's REST API.

import http.Request
import JsonDecode
import Types

Bitbucket := {
	bitbucket_api : Str,
	workspace : Str,
	repo_slug : Str,
}.{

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

			## Returns all pull requests on the specified repository.
			##
			## By default only open pull requests are returned. This can be controlled using the state query parameter. To retrieve pull requests that are in one of multiple states, repeat the state parameter for each individual state.
			encode_request : Bitbucket, [FirstPage, NextPage(Str)], { states : List([Open, Merged, Declined, Superseded]) } -> Request
			encode_request = |config, cursor, params| {
				match cursor {
					NextPage(url) => Request.from_method(GET).with_uri(url)
					FirstPage => {
						state_queries = params.states.map(
							|s| (
								"state",
								match s {
									Open => "OPEN"
									Merged => "MERGED"
									Declined => "DECLINED"
									Superseded => "SUPERSEDED"
								},
							),
						)
						Request.from_method(GET).with_uri(config |> api_url("pullrequests", UrlOptions.{ query: state_queries }))
					}
				}
			}

			## Decode a page of pull requests from a JSON response body.
			decode_response : List(U8) -> Try(Types.Paginated(Types.PullRequest), _)
			decode_response = |bytes| {
				JsonDecode.decode_pull_request_page(bytes)
			}
		}
	}
}

UrlOptions := { query : List((Str, Str)) ?? [] }

api_url : Bitbucket, Str, UrlOptions -> Str
api_url = |config, name, options| {
	queries = options.query |> List.map(|(k, v)| "${k}=${v}") |> Str.join_with("&")
	"${config.bitbucket_api}/2.0/repositories/${config.workspace}/${config.repo_slug}/${name}?${queries}"
}
