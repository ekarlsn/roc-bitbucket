
Types := {}.{
	PullRequestState : [Open, Declined, Merged, Superseded]

	Account : {
		uuid : Str,
		display_name : Str,
	}

	Participant : {
		user : Account,
		role : [Participant, Reviewer],
		approved : Bool,
		state : [Approved, ChangesRequested, Null],
		participated_on : Str,
	}

	PullRequest : {
		id : U64,
		title : Str,
		summary : {
			raw : Str,
			markup : Str,
			html : Str,
		},
		state : PullRequestState,
		author : Account,
		links : { html : { href : Str } },
		comment_count : U64,
		created_on : Str,
		updated_on : Str,
		reviewers : List(Account),
		participants : List(Participant),
		draft : Bool,
		queued : Bool,
	}

	## One page of results.
	## `previous` holds the URL of the previous page, when there is one.
	## `next` holds the URL of the following page, when there is one.
	Paginated(item) : {
		values : List(item),
		next : Try(Str, [Missing]),
		previous : Try(Str, [Missing]),
	}
}
