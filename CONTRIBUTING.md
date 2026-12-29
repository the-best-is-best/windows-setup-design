# Contributing

Pull requests and issues are welcome: themes, accessibility, engine decision guides, secure packaging patterns, updater design, examples, and reproducible Windows acceptance tests.

- Keep `skills/windows-setup-design/SKILL.md` concise; place deep guidance in focused files under `skills/windows-setup-design/references/` and link them from `SKILL.md`.
- Verify official documentation for platform- or vendor-specific claims; note version/edition constraints and limitations honestly.
- Include expected behavior, test environment, and actual results for new technical claims. A source build is not proof of a real Windows install.
- Use original or appropriately licensed design assets and credit external references. Never commit proprietary binaries, credentials, signing certificates/keys, customer data, or private machine paths.
- Preserve safe boundaries: no unexpected elevation or destructive action, no authentication bypass, no raw passwords in command lines/logs, and no silent reinitialization of user data.
- Validate YAML frontmatter (`name` matching directory, non-empty `description`), every relative Markdown link and preview image, PNG dimensions, and embedded JSON/XML/YAML examples by running `python .github/scripts/validate_skill.py` before opening a pull request. CI also AST-checks PowerShell code blocks without executing them.

Contributions are distributed under the repository's [MIT License](LICENSE).
