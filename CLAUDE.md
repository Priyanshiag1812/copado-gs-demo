# Project: Account Health demo (Gearset setup)

This is a Salesforce DX project. The release tool is Gearset: its pipeline promotes
changes between environments, and its CI jobs validate pull requests and deploy.
Use the Salesforce CLI (`sf`) to build and test in the dev org, Git and `gh` for
branches and pull requests, the Gearset connector for the pipeline, and the
connected Jira site for the stories.

## Salesforce orgs (CLI aliases)
- `dev`  : development org. Build and test here. It is the default org for this project.
           In the Gearset pipeline it is the developer sandbox environment.
- `uat`  : Gearset environment UAT (branch `uat`).
- `prod` : Gearset environment Production (branch `main`).

## Gearset
- Pipeline: `Account Health Pipeline`. Environments: dev (developer sandbox) -> UAT -> Production.
- A CI job per environment watches its branch and deploys to its org when the branch changes.
  The CI jobs also validate pull requests (Apex tests, static code analysis, code coverage).
- Feature branches start from `main` and are named `feature/<story key>-<short-name>`,
  for example `feature/GS-1-account-health`.
- Gearset moves a feature through the pipeline with promotion pull requests
  (`gs-pipeline/<feature branch>_-_<environment branch>`). A pull request you open from a
  feature branch into `uat` is turned into such a promotion pull request by Gearset.

## Jira
- Jira space: `Copado GS Demo`, key `GS`. Story keys look like `GS-1`.
- Use only space GS. Never read or change any other Jira space.
- Put the story key in branch names, commit messages and pull request titles.

## Release path (dev -> UAT -> Production)
1. Build and test in the dev org on the feature branch; commit and push it.
2. Open a pull request from the feature branch into `uat`. Gearset validates it.
3. A reviewer must approve the promotion pull request before it is promoted. Ask the user for
   approval and wait. (The team shares one GitHub login, so the reviewer approves with a
   comment on the pull request, "Approved for UAT by <name>", not with GitHub's Approve button.)
4. Promote it to UAT with Gearset. Gearset's UAT CI job deploys to the uat org.
   When that deployment has finished, run `./scripts/release-check.sh uat`.
5. Promote the feature to Production with Gearset: its promotion pull request into `main`
   must also be approved first, in the same way ("Approved for Production by <name>"). Gearset's Production CI job deploys to prod.
   When that deployment has finished, run `./scripts/release-check.sh prod`.
- Promote through Gearset. Do not merge pipeline pull requests yourself with git or gh.

## Scripts
- `./scripts/release-check.sh <uat|prod>`: after Gearset has deployed to an org, assigns the
  Account_Health_User permission set and runs the smoke check.
  Exit 0 = RELEASE CHECK PASSED. Log in `reports/release-check-<org>-<time>.log`.

## Rules
- Do not change files in `scripts/` or `manifest/` unless asked.
- Never force-push. Never delete an org.
- Never run `scripts/reset-git.sh`, `scripts/reset-org.sh` or `scripts/prepare-start.sh`.
