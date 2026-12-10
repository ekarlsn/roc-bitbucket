## Fetch the list of open pull requests from a Bitbucket repository by
## building `http.Request` values explicitly with `Bitbucket.Endpoint`, and
## sending them with basic-cli's `Http` module directly — instead of going
## through a reusable `BitbucketClient`.
app [main!] {
	bitbucket: "../main.roc",
	http: "https://github.com/roc-lang/http/releases/download/1.0.0/6ZUwqYhCS8PU9Mo6MF7oV82ET2o7KYb57CLKDq4cq4sS.tar.zst",
	pf: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst",
}

import pf.Http
import pf.Stdout
import pf.Url
import http.Request
import http.Response
import bitbucket.Bitbucket
import bitbucket.Types

bitbucket : Bitbucket
bitbucket = {
	bitbucket_api: "https://api.bitbucket.org",
	workspace: "atlassian",
	repo_slug: "atlassian-connect-express",
}

main! : List(_) => Try({}, _)
main! = |_args| {
	# repo = bitbucket |> fetch_repository!()?
	# Stdout.line!("Repository: ${repo.full_name} (private: ${Str.inspect(repo.is_private)})")?

	prs = bitbucket |> fetch_pull_request_pages!(FirstPage)?
	Stdout.line!("Open pull requests (${U64.to_str(prs.len())}):")?

	print_pull_requests!(prs)?

	Ok({})
}

## Send and receive a repository request
fetch_repository! : Bitbucket => Try(Bitbucket.Repository, _)
fetch_repository! = |bb| {
	request = bb |> Bitbucket.Endpoint.Repository.encode_request
	response = send!(request)?
	repo = response.body() |> Bitbucket.Endpoint.Repository.decode_response ? JsonFailed

	Ok(repo)
}

## Send an request for a page of pull requests, following
## pagination by building a fresh request for each page's `next` URL.
fetch_pull_request_pages! : Bitbucket, [FirstPage, NextPage(Str)] => Try(List(Types.PullRequest), _)
fetch_pull_request_pages! = |bb, cursor| {
	request = bb |> Bitbucket.Endpoint.ListPullRequests.encode_request(cursor, { states: [Open] })
	response = send!(request)?
	body_str = response.body() |> Str.from_utf8_lossy
	_ = Stdout.line!(body_str)
	page = response.body() |> Bitbucket.Endpoint.ListPullRequests.decode_response ? JsonFailed

	match page.next {
		Err(Missing) => Ok(page.values)
		Ok(next_url) => {
			rest = bb |> fetch_pull_request_pages!(NextPage(next_url))?

			Ok(List.concat(page.values, rest))
		}
	}
}

send! : Request.Request => Try(Response.Response, _)
send! = |request| {
	url = Url.parse(Request.uri(request)) ? |err| InvalidUrl(err)

	match Http.send!(request.with_uri(Url.to_str(url)), {}) {
		Ok(response) => Ok(response)
		Err(err) => Err(SendFailed(err))
	}
}

print_pull_requests! : List(Types.PullRequest) => Try({}, _)
print_pull_requests! = |prs|
	match prs {
		[] => Ok({})
		[first, .. as rest] => {
			Stdout.line!("  #${U64.to_str(first.id)} ${first.title} (by ${first.author.display_name}) - ${first.links.html.href}")?
			print_pull_requests!(rest)
		}
	}
