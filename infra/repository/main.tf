module "github_repository" {
  source  = "pagopa-dx/github-environment-bootstrap/github"
  version = "~> 3.0"

  repository = {
    name            = "dx-release-test"
    description     = "Sandbox for DX release workflow tests"
    topics          = []
    reviewers_teams = []
  }
}
