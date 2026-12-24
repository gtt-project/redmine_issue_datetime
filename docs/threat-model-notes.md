# Notes on the threat model

The files `threat-model.md`, `threat-model.yaml` and `threat-model.json` in the
repository root were written in December 2026 with the Alpha-Omega
[threat-model plugin](https://github.com/alpha-omega-security/threat-model),
version 1.2.1 at commit `192fd60cd0afe8851128ce4c68ed68c174c11948`, and the
Geolonia question bank (the parts on hosted services and on upkeep). A
maintainer answered the questions below and accepted the model in 2026-12.

## Questions and answers

- **Q1**: Are the scope and the roles right?
  Answer: yes. One Redmine instance, administrators trusted, every other user
  trusted only for what Redmine grants, `test/` and `.github/` out of scope.
- **Q2**: Which databases are supported?
  Answer: PostgreSQL, as in CI. Others may work, and nothing is claimed for
  them.
- **Q3**: Is it right that the plugin starts no processes, opens no
  connections, and reads no files or environment variables?
  Answer: yes, and a change to that is a trigger for §1.16.
- **Q4**: Which channel should receive security reports?
  Answer: the GTT Project policy that already applies to all repositories:
  GitHub private vulnerability reporting first, and the e-mail address in that
  policy as the fallback.
- **Q5**: Are the access rules in §1.11 complete and worded correctly?
  Answer: yes. They now cover the issue form and Redmine's issue API as well as
  the plugin's own routes.
- **Q6**: Are administrators, server operators and the network out of scope as
  attackers?
  Answer: yes. TLS and administrator accounts are the operator's job.
- **Q7**: May the API tell a hidden issue (403) from a missing one (404)?
  Answer: yes, because Redmine's own issue pages do the same.
- **Q8**: Is it acceptable that the project list has no limit?
  Answer: yes for now, as a stated limit. Paging would move it to §1.11.
- **Q9**: Is "a later write wins" acceptable for the plugin's API and the
  repair task?
  Answer: yes, as a stated limit.
- **Q10**: How is this model kept up to date?
  Answer: `strict` policy, bound again to each release.

## Keeping it up to date

Check the model at each release, and when one of the conditions in section 1.16
applies:

1. Compare its statements with the code, and set the new commit in section 1.1.
2. Regenerate the YAML and the JSON, and run the plugin's validator:

```bash
python3 tests/harness/validate_model.py threat-model.md threat-model.yaml --json-report threat-model.json --source-root .
```

The commands run from a checkout of the threat-model plugin, with the paths
adjusted to this repository.

## What was left out

The model describes the plugin as it is at the commit it names. Ideas for
improvements belong in issues and pull requests, not in the model. The table
that routes the backtest items is not published, only its totals.
