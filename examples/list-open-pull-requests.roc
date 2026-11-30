## Fetch the list of open pull requests from a Bitbucket repository, using a
## reusable `BitbucketClient`.
app [main!] {
	bitbucket: "../main.roc",
	http: "https://github.com/roc-lang/http/releases/download/1.0.0/6ZUwqYhCS8PU9Mo6MF7oV82ET2o7KYb57CLKDq4cq4sS.tar.zst",
	pf: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst",
}

import pf.Http
import pf.Stdout
import pf.Url
import http.Request
import bitbucket.BitbucketConfig
import bitbucket.BitbucketClient

bb_client : BitbucketClient.BitbucketClient(_)
bb_client = {
	config: {
		bitbucket_api: "https://api.bitbucket.org",
		workspace: "atlassian",
		repo_slug: "atlassian-connect-express",
	},
	http_get: |url_str| {
		url = Url.parse(url_str) ? |err| InvalidUrl(err)
		response = Http.send!(Request.from_method(GET).with_uri(Url.to_str(url)), {}) ? |err| SendFailed(err)
		Ok(response.body())
	},
}

main! : List(_) => Try({}, _)
main! = |_args| {
	repo = bb_client.get_repository!() ? |err| FetchRepositoryFailed(err)
	Stdout.line!("Repository: ${repo.full_name} (private: ${Str.inspect(repo.is_private)})")?

	prs = bb_client.fetch_open_pull_requests!() ? |err| FetchPullRequestsFailed(err)

	Stdout.line!("Open pull requests (${U64.to_str(prs.len())}):")?

	print_pull_requests!(prs)?

	Ok({})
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
