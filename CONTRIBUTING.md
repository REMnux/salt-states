# Contributing to REMnux

Thank you for helping improve REMnux. Here's how you can take part.

## Add or update a tool

Each tool in the distro is installed by a Salt state file in this repository. To add a tool or fix an existing one, follow [Contribute a Salt State File](https://docs.remnux.org/get-involved/add-or-update-tools/contribute-a-salt-state-file), which walks through creating the file, testing it in a Docker container, adding its metadata, and opening a pull request. The [README](README.md) describes the repository layout, the frontmatter fields, and the testing and audit scripts.

Before you start on a new tool, consider opening an issue in this repository or contacting Lenny Zeltser through the channels listed at https://zeltser.com/about, to confirm the tool fits the distro.

## Report a problem or ask a question

Open an issue in the repository that matches your topic, as described in [Ask and Answer Questions](https://docs.remnux.org/get-involved/ask-and-answer-questions):

- Tools and their configuration in the distro: [REMnux/salt-states](https://github.com/REMnux/salt-states/issues)
- The REMnux installer and Debian packages: [REMnux/distro](https://github.com/REMnux/distro/issues)
- The documentation site: [REMnux/docs](https://github.com/REMnux/docs/issues)
- Docker images: [REMnux/docker](https://github.com/REMnux/docker/issues)
- The remnux.org website: [REMnux/website-source](https://github.com/REMnux/website-source/issues)

If you know the answer to an open issue, please share it.

## Other ways to help

- Contribute a Debian package or a Dockerfile. See [Add or Update Tools](https://docs.remnux.org/get-involved/add-or-update-tools).
- Write about the tools. See [Write About the Tools](https://docs.remnux.org/get-involved/write-about-the-tools).

## Pull requests

Keep each pull request to one tool or one fix. For a change to how a tool is installed or configured, test it as the README describes and include the output of a successful `salt-call` run in the description. For other changes, explain how you checked them. The README describes the frontmatter lint and the architecture audit in `.ci/`, which also runs in GitHub Actions when state files change.

By contributing, you agree that your contributions are licensed under the [GNU General Public License v3.0](LICENSE), the license of this repository.

## Code of conduct

REMnux follows the [Contributor Covenant](CODE_OF_CONDUCT.md).
