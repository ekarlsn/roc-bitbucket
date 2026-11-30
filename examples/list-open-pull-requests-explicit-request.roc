## Fetch the list of open pull requests from a Bitbucket repository by
## building `http.Request` values explicitly with `BitbucketRequest`, and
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
import bitbucket.BitbucketConfig
import bitbucket.BitbucketRequest

config : BitbucketConfig.BitbucketConfig
config = {
	bitbucket_api: "https://api.bitbucket.org",
	workspace: "atlassian",
	repo_slug: "atlassian-connect-express",
}

main! : List(_) => Try({}, _)
main! = |_args| {
	repo = fetch_repository!(BitbucketRequest.repository_request(config)) ? |err| FetchRepositoryFailed(err)
	Stdout.line!("Repository: ${repo.full_name} (private: ${Str.inspect(repo.is_private)})")?

	prs = fetch_pull_request_pages!(BitbucketRequest.open_pull_requests_request(config)) ? |err| FetchPullRequestsFailed(err)

	Stdout.line!("Open pull requests (${U64.to_str(prs.len())}):")?

	print_pull_requests!(prs)?

	Ok({})
}

## Send a single already-built request and decode it as a `Repository`.
fetch_repository! : Request.Request => Try(BitbucketConfig.Repository, _)
fetch_repository! = |request| {
	response = send!(request)?
	repo = BitbucketConfig.decode_repository(response.body()) ? JsonFailed

	Ok(repo)
}

## Send an already-built request for a page of pull requests, following
## pagination by building a fresh request for each page's `next` URL.
fetch_pull_request_pages! : Request.Request => Try(List(BitbucketConfig.PullRequest), _)
fetch_pull_request_pages! = |request| {
	response = send!(request)?
	page = BitbucketConfig.decode_pull_request_page(response.body()) ? JsonFailed

	match page.next {
		Err(Missing) => Ok(page.values)
		Ok(next_url) => {
			rest = fetch_pull_request_pages!(BitbucketRequest.pull_requests_page_request(next_url))?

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

print_pull_requests! : List(BitbucketConfig.PullRequest) => Try({}, _)
print_pull_requests! = |prs|
	match prs {
		[] => Ok({})
		[first, .. as rest] => {
			Stdout.line!("  #${U64.to_str(first.id)} ${first.title} (by ${first.author.display_name}) - ${first.links.html.href}")?
			print_pull_requests!(rest)
		}
	}
