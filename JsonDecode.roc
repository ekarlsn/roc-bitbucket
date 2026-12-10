
import Types

JsonDecode := {}.{
	decode_pull_request_page : List(U8) -> Try(Types.Paginated(Types.PullRequest), _)
	decode_pull_request_page = |bytes| {
		body = Str.from_utf8(bytes) ? |_| BadBody

		page : Types.Paginated(JsonPullRequest)
		page = Json.parse(body) ? JsonErr

		Ok({
			values: page.values.map_try(|p| p |> to_pull_request)?,
			next: page.next,
			previous: page.previous,
		})
	}

}

JsonAccount : {
	uuid : Str,
	display_name : Str,
}

JsonParticipant : {
	user : JsonAccount,
	role : Str,
	approved : Bool,
	state : Str,
	participated_on : Str,
}

JsonPullRequest : {
	id : U64,
	title : Str,
	summary : {
		raw : Str,
		markup : Str,
		html : Str,
	},
	state : Str,
	author : JsonAccount,
	links : { html : { href : Str } },
	comment_count : U64,
	created_on : Str,
	updated_on : Str,
	reviewers : Try(List(JsonAccount), [Missing]),
	participants : Try(List(JsonParticipant), [Missing]),
	draft : Bool,
	queued : Bool,
}

to_account : JsonAccount -> Types.Account
to_account = |json| {
	uuid: json.uuid,
	display_name: json.display_name,
}

to_participant : JsonParticipant -> Try(Types.Participant, [UnexpectedValue])
to_participant = |json| Ok({
	user: to_account(json.user),
	role: match json.role {
		"PARTICIPANT" => Participant
		"REVIEWER" => Reviewer
		_ => return Err(UnexpectedValue)
	},
	approved: json.approved,
	state: match json.state {
		"approved" => Approved
		"changes_requested" => ChangesRequested
		"null" => Null
		_ => return Err(UnexpectedValue)
	},
	participated_on: json.participated_on,
})

to_pull_request_state : Str -> Try(Types.PullRequestState, [UnexpectedValue])
to_pull_request_state = |state| {
	match state {
		"OPEN" => Ok(Open)
		"DECLINED" => Ok(Declined)
		"MERGED" => Ok(Merged)
		"SUPERSEDED" => Ok(Superseded)
		_ => Err(UnexpectedValue)
	}
}

to_pull_request : JsonPullRequest -> Try(Types.PullRequest, [UnexpectedValue])
to_pull_request = |json| Ok({
	id: json.id,
	title: json.title,
	summary: {
		raw: json.summary.raw,
		markup: json.summary.markup,
		html: json.summary.html,
	},
	state: (json.state |> to_pull_request_state)?,
	author: to_account(json.author),
	links: { html: { href: json.links.html.href } },
	comment_count: json.comment_count,
	created_on: json.created_on,
	updated_on: json.updated_on,
	reviewers: json.reviewers.ok_or([]),
	participants: json.participants.ok_or([]).map_try(|p| p |> to_participant)?,
	draft: json.draft,
	queued: json.queued,
})

expect {
	decoded = pr_static_str |> Str.to_utf8 |> JsonDecode.decode_pull_request_page
	decoded.is_ok()
}

pr_static_str =
	\\ {"values": [{"comment_count": 0, "task_count": 0, "type": "pullrequest", "id": 462, "title": ". Thank you!", "state": "OPEN", "draft": false, "merge_commit": null, "close_source_branch": false, "closed_by": null, "author": {"display_name": "Steffen Müller", "links": {"self": {"href": "https://api.bitbucket.org/2.0/users/%7B756f9bbf-5126-4467-85e5-deefcb7c200f%7D"}, "avatar": {"href": "https://avatar-management--avatars.us-west-2.prod.public.atl-paas.net/5f2ac1a0c9c094001ca2c0a8/1e522d55-170f-4c48-993d-7704330c95e6/128"}, "html": {"href": "https://bitbucket.org/%7B756f9bbf-5126-4467-85e5-deefcb7c200f%7D/"}}, "type": "user", "uuid": "{756f9bbf-5126-4467-85e5-deefcb7c200f}", "account_id": "5f2ac1a0c9c094001ca2c0a8", "nickname": "Steffen Müller"}, "reason": "", "created_on": "2024-03-21T13:34:08.838388+00:00", "updated_on": "2025-01-08T22:49:40.066785+00:00", "destination": {"branch": {"name": "master"}, "commit": {"hash": "d73b799599bd", "links": {"self": {"href": "https://api.bitbucket.org/2.0/repositories/atlassian/atlassian-connect-express/commit/d73b799599bd"}, "html": {"href": "https://bitbucket.org/atlassian/atlassian-connect-express/commits/d73b799599bd"}}, "type": "commit"}, "repository": {"type": "repository", "full_name": "atlassian/atlassian-connect-express", "links": {"self": {"href": "https://api.bitbucket.org/2.0/repositories/atlassian/atlassian-connect-express"}, "html": {"href": "https://bitbucket.org/atlassian/atlassian-connect-express"}, "avatar": {"href": "https://bytebucket.org/ravatar/%7B47b154f6-a82d-4e03-99ce-44fb75b4827c%7D?ts=138914"}}, "name": "atlassian-connect-express", "uuid": "{47b154f6-a82d-4e03-99ce-44fb75b4827c}"}}, "source": {"branch": {"name": "fix/aws-lambda", "links": {}}, "commit": null, "repository": null}, "links": {"self": {"href": "https://api.bitbucket.org/2.0/repositories/atlassian/atlassian-connect-express/pullrequests/462"}, "html": {"href": "https://bitbucket.org/atlassian/atlassian-connect-express/pull-requests/462"}, "commits": {"href": "https://api.bitbucket.org/2.0/repositories/atlassian/atlassian-connect-express/pullrequests/462/commits"}, "approve": {"href": "https://api.bitbucket.org/2.0/repositories/atlassian/atlassian-connect-express/pullrequests/462/approve"}, "request-changes": {"href": "https://api.bitbucket.org/2.0/repositories/atlassian/atlassian-connect-express/pullrequests/462/request-changes"}, "diff": {"href": "https://api.bitbucket.org/2.0/repositories/atlassian/atlassian-connect-express/diff/None?from_pullrequest_id=462&topic=true"}, "diffstat": {"href": "https://api.bitbucket.org/2.0/repositories/atlassian/atlassian-connect-express/diffstat/None?from_pullrequest_id=462&topic=true"}, "comments": {"href": "https://api.bitbucket.org/2.0/repositories/atlassian/atlassian-connect-express/pullrequests/462/comments"}, "activity": {"href": "https://api.bitbucket.org/2.0/repositories/atlassian/atlassian-connect-express/pullrequests/462/activity"}, "merge": {"href": "https://api.bitbucket.org/2.0/repositories/atlassian/atlassian-connect-express/pullrequests/462/merge"}, "decline": {"href": "https://api.bitbucket.org/2.0/repositories/atlassian/atlassian-connect-express/pullrequests/462/decline"}, "statuses": {"href": "https://api.bitbucket.org/2.0/repositories/atlassian/atlassian-connect-express/pullrequests/462/statuses"}, "mergeability_checks": {"href": "https://api.bitbucket.org/2.0/repositories/atlassian/atlassian-connect-express/pullrequests/462/mergeability/checks"}}, "summary": {"type": "rendered", "raw": "This pull request makes. Thank you!", "markup": "markdown", "html": "<p>This pull request makes ACE. Thank you!</p>"}, "queued": false}], "pagelen": 10, "size": 1, "page": 1}
