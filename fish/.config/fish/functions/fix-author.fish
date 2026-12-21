# Re-author this branch's unpushed commits with the email git now picks for the
# repo. Use it after adding a work remote to a repo that started with `git init`
# (its first commits got the personal email). Commits already on a remote are
# never touched.
function fix-author --description 'Re-author unpushed commits with the current git email'
    if not git rev-parse --verify -q HEAD >/dev/null 2>&1
        echo "fix-author: not in a git repo with commits" >&2
        return 1
    end

    set -l email (git config user.email)
    set -l commits (git rev-list --reverse HEAD --not --remotes)
    if test (count $commits) -eq 0
        echo "fix-author: no unpushed commits"
        return 0
    end

    echo "Re-authoring "(count $commits)" unpushed commit(s) as $email"
    set -l amend 'git commit --amend --no-edit --no-verify --allow-empty --reset-author'
    if git rev-parse --verify -q "$commits[1]^" >/dev/null
        git rebase --rebase-merges --exec $amend "$commits[1]^"
    else
        git rebase --rebase-merges --exec $amend --root
    end
    or begin
        echo "fix-author: rebase stopped. Fix it and run `git rebase --continue`, or undo with `git rebase --abort`." >&2
        return 1
    end
end
