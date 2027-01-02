# Changelog

All notable changes to harmon-init are documented here. Versioning is
[SemVer](https://semver.org) via git tags. Releases are intentional:
release-please maintains a rolling release PR from conventional commits — merge
it to publish the tag, GitHub release, and changelog entry. `task release:*`
remains a manual override. New entries are appended above by release-please;
entries at and below v3.0.0 were hand-written in
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) style.

## [5.34.0](https://github.com/evanharmon1/harmon-init/compare/v5.33.0...v5.34.0) (2027-01-02)


### Features

* chain issue planning and implementation ([2b9abc9](https://github.com/evanharmon1/harmon-init/commit/2b9abc9a381362cae40107a5bae809ba2e495c93)), refs [#768](https://github.com/evanharmon1/harmon-init/issues/768)
* run configured finders in challenge and review tasks ([93e62f4](https://github.com/evanharmon1/harmon-init/commit/93e62f4d680ffe699fba2610c4c84ab805c1b23d))


### Bug Fixes

* apply governing guidelines to finder prompts and scope snapshots ([48e9a66](https://github.com/evanharmon1/harmon-init/commit/48e9a66de592a0b6bf175d3588fa9e7772d958a3))
* bind CLI review inputs and commit guidelines to one subject ([c2adc3d](https://github.com/evanharmon1/harmon-init/commit/c2adc3d1eb8bb45c5e86cc268cb6517520765afd))
* bind finder dispatch to the captured review revision ([0ffeff9](https://github.com/evanharmon1/harmon-init/commit/0ffeff92ddef7aaf6a53dc86ef202690d5e40407))
* bind mixed reviews to the base registry and captured head ([d2e18cf](https://github.com/evanharmon1/harmon-init/commit/d2e18cf31b80f4227957b7798935fc66a1e999fb))
* preflight agent scope before running mixed finders ([cb5689e](https://github.com/evanharmon1/harmon-init/commit/cb5689eed3c03b089a44491a1a8c02f3faedd04d))
* preflight review scope across the selected finder list ([5d31252](https://github.com/evanharmon1/harmon-init/commit/5d31252f2d037708aa163bc0ff03d99d2eee1e1a))
* unify review subject checks and isolate commit policy ([d347624](https://github.com/evanharmon1/harmon-init/commit/d3476240cb17537f2edbdcdf5354a4b59259e8f5))

## [5.33.0](https://github.com/evanharmon1/harmon-init/compare/v5.32.1...v5.33.0) (2027-01-01)


### Features

* check external links in Astro CI ([aadf253](https://github.com/evanharmon1/harmon-init/commit/aadf253c1dd882a52fde01cc07f1706dafad52bf))
* **devcontainer:** persist and prune tool caches per profile ([4a9c1f1](https://github.com/evanharmon1/harmon-init/commit/4a9c1f1de10bc7a9e78f1567d5902a188e888859)), refs [#1251](https://github.com/evanharmon1/harmon-init/issues/1251)
* show Terraform plans in a sticky pull request comment ([889723a](https://github.com/evanharmon1/harmon-init/commit/889723a7d063ee7e5058b0777732d1357b230ea9))
* **vscode:** ship profile-aware tasks and debug configurations ([39612eb](https://github.com/evanharmon1/harmon-init/commit/39612eb5eda3a226a5979f7dc7b0edcd62633927)), refs [#1260](https://github.com/evanharmon1/harmon-init/issues/1260)
* **worktree:** reserve separate Convex ports for sibling worktrees ([1d8593c](https://github.com/evanharmon1/harmon-init/commit/1d8593ce6d8426d9a7ace994d719385e1884e149)), refs [#1104](https://github.com/evanharmon1/harmon-init/issues/1104)


### Bug Fixes

* **devcontainer:** clarify browser dependencies and isolate mount tests ([892426e](https://github.com/evanharmon1/harmon-init/commit/892426ed999e9c50d9a5b282ffc2dc6c02144bdd)), refs [#1251](https://github.com/evanharmon1/harmon-init/issues/1251)
* **devcontainer:** preserve offline Chromium and stable cache volumes ([20f64fe](https://github.com/evanharmon1/harmon-init/commit/20f64fec6b80703e164cf956b10d4b219255bdd4)), refs [#1251](https://github.com/evanharmon1/harmon-init/issues/1251)
* **devcontainer:** remove browser path shortcut and bound cache pruning ([639bb94](https://github.com/evanharmon1/harmon-init/commit/639bb941c92d8c20b64b810ebefec1f8a641dfca)), refs [#1251](https://github.com/evanharmon1/harmon-init/issues/1251)
* exercise Astro link failures and document HTTPS port exclusions ([0011cd1](https://github.com/evanharmon1/harmon-init/commit/0011cd18d0331bc0ff7cedf085380c8a0fe7d904))
* guard Astro link tests and clarify offline coverage ([09618d8](https://github.com/evanharmon1/harmon-init/commit/09618d80950dbded5db583b9b6012224a8a70db3))
* prevent moved bases from failing Terraform no-op PRs ([ee8bb6c](https://github.com/evanharmon1/harmon-init/commit/ee8bb6c31dabe111b9efa56207f12d332dd2f2bb))
* reject stale Terraform plans and verify comment retirement ([451ebbc](https://github.com/evanharmon1/harmon-init/commit/451ebbcbd118414fc293266f6921c004f911c3ec))
* **worktree:** bind pending Convex ports to checkout lifetime ([0cc9abc](https://github.com/evanharmon1/harmon-init/commit/0cc9abc09758a799fef7dad9b9e9d59bb53ed4fc)), refs [#1104](https://github.com/evanharmon1/harmon-init/issues/1104)
* **worktree:** defer Convex startup until ports are reserved ([c3eb844](https://github.com/evanharmon1/harmon-init/commit/c3eb844a2d87baab68192f80a8d1b724f16fe48f)), refs [#1104](https://github.com/evanharmon1/harmon-init/issues/1104)
* **worktree:** discover pending Convex ports from package-only refs ([edb2b35](https://github.com/evanharmon1/harmon-init/commit/edb2b356590b23975b1308162862c1856080786a)), refs [#1104](https://github.com/evanharmon1/harmon-init/issues/1104)
* **worktree:** honor Convex deployment selection before startup ([afc3b8f](https://github.com/evanharmon1/harmon-init/commit/afc3b8fd4f080e5407ca53c87bbeb6ddfc3ce2cc)), refs [#1104](https://github.com/evanharmon1/harmon-init/issues/1104)
* **worktree:** isolate legacy Convex state and honor anonymous opt-outs ([aab242e](https://github.com/evanharmon1/harmon-init/commit/aab242ee29fe34aedcd7de228811d18d8ad53a28)), refs [#1104](https://github.com/evanharmon1/harmon-init/issues/1104)
* **worktree:** keep reservations with their owning checkout during installs ([8e99a80](https://github.com/evanharmon1/harmon-init/commit/8e99a80b9c771da6566da6045e2f85584e210c47)), refs [#1104](https://github.com/evanharmon1/harmon-init/issues/1104)
* **worktree:** prefer the target Convex CLI for sandbox setup ([8644e6e](https://github.com/evanharmon1/harmon-init/commit/8644e6eae76e95e800a89a4286bf5d1ae10e11fb)), refs [#1104](https://github.com/evanharmon1/harmon-init/issues/1104)
* **worktree:** preserve named Convex selections and quoted dotenv values ([7cfbdfb](https://github.com/evanharmon1/harmon-init/commit/7cfbdfb834bde5ebe3931f249af0e769e44b89be)), refs [#1104](https://github.com/evanharmon1/harmon-init/issues/1104)
* **worktree:** skip Convex pushes and track pending ports across moves ([edc9181](https://github.com/evanharmon1/harmon-init/commit/edc9181d251c2aefed569aeb5b304f72fb38e2ff)), refs [#1104](https://github.com/evanharmon1/harmon-init/issues/1104)
* **worktree:** synchronize Git setup in parallel port tests ([8eb57ec](https://github.com/evanharmon1/harmon-init/commit/8eb57ecf01979920eec5132f68c9dfd38129eae6))
* **worktree:** validate one Convex reservation through the last hook ([90c455a](https://github.com/evanharmon1/harmon-init/commit/90c455a1b629b43e963d4c32c6a7729573c88b6d)), refs [#1104](https://github.com/evanharmon1/harmon-init/issues/1104)

## [5.32.1](https://github.com/evanharmon1/harmon-init/compare/v5.32.0...v5.32.1) (2026-12-31)


### Bug Fixes

* **tasks:** honor gate worker limits in rendered tests ([0a41e9c](https://github.com/evanharmon1/harmon-init/commit/0a41e9c4523a7cf029f43a5d14dac275910bebd2)), refs [#2171](https://github.com/evanharmon1/harmon-init/issues/2171)
* **tests:** bound glob-selected legacy Vitest pools ([cc5f0fb](https://github.com/evanharmon1/harmon-init/commit/cc5f0fb00784cb795d7d3af822edfb8a2271ce2f)), refs [#2171](https://github.com/evanharmon1/harmon-init/issues/2171)
* **tests:** bound legacy Vitest typechecker projects ([606484d](https://github.com/evanharmon1/harmon-init/commit/606484d1ca8f3ea7b2e1d29d066010b7efeeec2b)), refs [#2171](https://github.com/evanharmon1/harmon-init/issues/2171)
* **tests:** cap resolved runner worker counts ([1cc47a6](https://github.com/evanharmon1/harmon-init/commit/1cc47a6989a843b332df262e203388cffd1c4f78)), refs [#2171](https://github.com/evanharmon1/harmon-init/issues/2171)
* **tests:** cap resolved Vitest workers before native scheduling ([4f78137](https://github.com/evanharmon1/harmon-init/commit/4f7813718e85eb8c89f55e4d8401c1eb41d9a70f)), refs [#2171](https://github.com/evanharmon1/harmon-init/issues/2171)
* **tests:** clamp legacy pools and isolate Playwright launch ([b1a7bc6](https://github.com/evanharmon1/harmon-init/commit/b1a7bc60b40c41ea51743d29ede34d2fcc1ad64b)), refs [#2171](https://github.com/evanharmon1/harmon-init/issues/2171)
* **tests:** decouple Vitest admission from reporters ([c9834a0](https://github.com/evanharmon1/harmon-init/commit/c9834a0fb7ea05d9805119a012aaf1b4f5064f9f)), refs [#2171](https://github.com/evanharmon1/harmon-init/issues/2171)
* **tests:** distinguish browser modes in task tier checks ([d31e126](https://github.com/evanharmon1/harmon-init/commit/d31e12618baa57ccc8caa801520a496a485559c2)), refs [#2171](https://github.com/evanharmon1/harmon-init/issues/2171)
* **tests:** finish Vitest teardown before the exit watchdog ([bb89627](https://github.com/evanharmon1/harmon-init/commit/bb896273ffdfb9b6bbded3d93091454b0e38977e)), refs [#2171](https://github.com/evanharmon1/harmon-init/issues/2171)
* **tests:** keep native Vitest startup in admitted runs ([3a5ada6](https://github.com/evanharmon1/harmon-init/commit/3a5ada6b95bc62d921791906339a18d748fb5ea0)), refs [#2171](https://github.com/evanharmon1/harmon-init/issues/2171)
* **tests:** preserve npm settings in admitted runners ([8425f7d](https://github.com/evanharmon1/harmon-init/commit/8425f7d8404a8c9182976532a72a0aa49c19d46d)), refs [#2171](https://github.com/evanharmon1/harmon-init/issues/2171)
* **tests:** preserve relocated Playwright and Bash 3.2 launches ([dc7caed](https://github.com/evanharmon1/harmon-init/commit/dc7caedf1c4d5d3ee3e5bb55bcb4606f35fb53d0)), refs [#2171](https://github.com/evanharmon1/harmon-init/issues/2171)
* **tests:** preserve Vitest run arguments and browser ceilings ([697a766](https://github.com/evanharmon1/harmon-init/commit/697a766d2f29bff1b9648ceb1e216dca80f49e5a)), refs [#2171](https://github.com/evanharmon1/harmon-init/issues/2171)
* **tests:** preserve Vitest serial tail group order ([978322c](https://github.com/evanharmon1/harmon-init/commit/978322cf8f7e1cc02c743b47c1d0c728a6bff925)), refs [#2171](https://github.com/evanharmon1/harmon-init/issues/2171)
* **tests:** resolve Playwright shim targets before launch ([eb37653](https://github.com/evanharmon1/harmon-init/commit/eb37653bd6af31c77f214a62dcf61699cbbf6ccc)), refs [#2171](https://github.com/evanharmon1/harmon-init/issues/2171)
* **tests:** restore native runner launch and shutdown ([4e4f413](https://github.com/evanharmon1/harmon-init/commit/4e4f413af1f1b1829aa91777442738a7f54d25d4)), refs [#2171](https://github.com/evanharmon1/harmon-init/issues/2171)
* **tests:** scope worker limits to native runner execution ([6c5f934](https://github.com/evanharmon1/harmon-init/commit/6c5f9346b1e5e9fa1f6db46a8624c32c50d07c08)), refs [#2171](https://github.com/evanharmon1/harmon-init/issues/2171)
* **tests:** serialize mixed Vitest pools under an admitted limit ([e7c4ba6](https://github.com/evanharmon1/harmon-init/commit/e7c4ba69152eecbe497a076f5258bac4d5760544)), refs [#2171](https://github.com/evanharmon1/harmon-init/issues/2171)

## [5.32.0](https://github.com/evanharmon1/harmon-init/compare/v5.31.0...v5.32.0) (2026-12-30)


### Features

* **deps:** verify oh-my-pi releases before updating both Linux pins ([#2432](https://github.com/evanharmon1/harmon-init/issues/2432)) ([bfcdaf1](https://github.com/evanharmon1/harmon-init/commit/bfcdaf1426504189c621bacf22527a25132d8c1c))


### Bug Fixes

* **devcontainer:** update shared image to 8ba09fca ([#2435](https://github.com/evanharmon1/harmon-init/issues/2435)) ([5f35665](https://github.com/evanharmon1/harmon-init/commit/5f3566556be494cfa46d4578410345b9f5e890e6))

## [5.31.0](https://github.com/evanharmon1/harmon-init/compare/v5.30.0...v5.31.0) (2026-12-29)


### Features

* **devflow:** let policy decide what follows a failed full gate once the budget is spent ([#2414](https://github.com/evanharmon1/harmon-init/issues/2414)) ([422e9ba](https://github.com/evanharmon1/harmon-init/commit/422e9ba2ec5292f8876f0174a5b6b68fd5f7ddeb))


### Bug Fixes

* **devcontainer:** update shared image to 40e224f9 ([#2422](https://github.com/evanharmon1/harmon-init/issues/2422)) ([9fbaefd](https://github.com/evanharmon1/harmon-init/commit/9fbaefd749b23e09a6ea6c86a0e1e005edd9f7b7))
* **devcontainer:** update shared image to ff4f7f53 ([#2391](https://github.com/evanharmon1/harmon-init/issues/2391)) ([8b03ac6](https://github.com/evanharmon1/harmon-init/commit/8b03ac636890d02b253e0fc20925cd9ca6ff63c7))
* **devflow:** describe how to override one session limit in the guide ([#2417](https://github.com/evanharmon1/harmon-init/issues/2417)) ([5505442](https://github.com/evanharmon1/harmon-init/commit/55054425bd652ab6f47ff69c436c3eb18076e407))
* **tasks:** leave the SSH command to Git when task validate prepares Terraform ([#2418](https://github.com/evanharmon1/harmon-init/issues/2418)) ([8196bea](https://github.com/evanharmon1/harmon-init/commit/8196bea7c4db814fb5255447b2c2437dfa972701))
* **template:** sync harmon-devkit skills to v0.88.0 ([#2426](https://github.com/evanharmon1/harmon-init/issues/2426)) ([f2a18cb](https://github.com/evanharmon1/harmon-init/commit/f2a18cbc810ce0043cc88344988409e8c413a560))

## [5.30.0](https://github.com/evanharmon1/harmon-init/compare/v5.29.1...v5.30.0) (2026-12-28)


### Features

* **devflow:** let a repository declare the activity that promoting a pull request may cause ([#2412](https://github.com/evanharmon1/harmon-init/issues/2412)) ([90d7b06](https://github.com/evanharmon1/harmon-init/commit/90d7b06f5f7142a24f3a531e1f1df6de731ea3d5)), refs [#2370](https://github.com/evanharmon1/harmon-init/issues/2370)


### Bug Fixes

* **tasks:** prepare Terraform when task validate runs on a fresh checkout ([#2411](https://github.com/evanharmon1/harmon-init/issues/2411)) ([b7cc30f](https://github.com/evanharmon1/harmon-init/commit/b7cc30fdfcd7f83a8e997b5df76d2f95baaa9ac5))
* **tests:** let only the child set its process group in the merge-guard helper ([#2407](https://github.com/evanharmon1/harmon-init/issues/2407)) ([0aa43f7](https://github.com/evanharmon1/harmon-init/commit/0aa43f77847fed0e5718dbba06d81d6c86671ac9))

## [5.29.1](https://github.com/evanharmon1/harmon-init/compare/v5.29.0...v5.29.1) (2026-12-27)


### Bug Fixes

* **codex-review:** set the reasoning effort with the --effort option ([#2404](https://github.com/evanharmon1/harmon-init/issues/2404)) ([ff4f7f5](https://github.com/evanharmon1/harmon-init/commit/ff4f7f5318fbf30c2d725e7ddc6b06e67a555ae3))
* **devflow:** keep the derived tier in the vendored skills too (harmon-devkit v0.87.0) ([#2406](https://github.com/evanharmon1/harmon-init/issues/2406)) ([0d379cb](https://github.com/evanharmon1/harmon-init/commit/0d379cbb31a8c47aa0ec7305ed7dd59995c013c3))

## [5.29.0](https://github.com/evanharmon1/harmon-init/compare/v5.28.0...v5.29.0) (2026-12-27)


### Features

* **ci:** send failures of unattended runs to Slack, Telegram or Discord ([#2402](https://github.com/evanharmon1/harmon-init/issues/2402)) ([af77dd1](https://github.com/evanharmon1/harmon-init/commit/af77dd1f2b8fedc8b35b96055a85829996d9585c))


### Bug Fixes

* **claude-review:** let Claude review a pull request that already carries a claim label ([#2390](https://github.com/evanharmon1/harmon-init/issues/2390)) ([1995267](https://github.com/evanharmon1/harmon-init/commit/199526723dcc3963d0a029ec5d2b523243ef58ab))
* **claude-review:** let reviews read the pull request diff ([#2403](https://github.com/evanharmon1/harmon-init/issues/2403)) ([aab5a2d](https://github.com/evanharmon1/harmon-init/commit/aab5a2d19d9d0010f575a48baa5db8fbea9e9403))
* **codex-review:** stop Codex from running the test suite during a review ([#2397](https://github.com/evanharmon1/harmon-init/issues/2397)) ([b8fa6dc](https://github.com/evanharmon1/harmon-init/commit/b8fa6dc55c5aabb94b8ecaa57e819421a4fb06d5))
* **devflow:** keep the derived tier when a rigor is chosen ([#2396](https://github.com/evanharmon1/harmon-init/issues/2396)) ([c01f870](https://github.com/evanharmon1/harmon-init/commit/c01f870771c363e0cbce1faecf723671784adb45))
* **output:** end the progress spinner when it misses its first stop signal ([#2400](https://github.com/evanharmon1/harmon-init/issues/2400)) ([7bb7c17](https://github.com/evanharmon1/harmon-init/commit/7bb7c178dcc2c930b32de3f9eae69d3f09bdff8d))
* **tasks:** let a new Terraform repository without providers pass the provider lock check ([#2394](https://github.com/evanharmon1/harmon-init/issues/2394)) ([f707392](https://github.com/evanharmon1/harmon-init/commit/f707392714984fef12c369da40dfcbd956eeaa4e))

## [5.28.0](https://github.com/evanharmon1/harmon-init/compare/v5.27.0...v5.28.0) (2026-12-25)


### Features

* **devcontainer:** generate agent access to related repos from the list ([#2363](https://github.com/evanharmon1/harmon-init/issues/2363)) ([cde2182](https://github.com/evanharmon1/harmon-init/commit/cde21820f34bf24bb3960d815173f97454d5e85b))
* **devcontainer:** list harmon-init and harmon-devkit by default in new repos ([#2352](https://github.com/evanharmon1/harmon-init/issues/2352)) ([3b85f80](https://github.com/evanharmon1/harmon-init/commit/3b85f80170d97d200637566997f8aba9b6383849))


### Bug Fixes

* **codex-review:** accept the finder and policy flags the pinned skills pass ([#2367](https://github.com/evanharmon1/harmon-init/issues/2367)) ([d8a77a6](https://github.com/evanharmon1/harmon-init/commit/d8a77a6b69debca2abd5b9a58264575a6fea472a))
* **codex-review:** show Codex's progress during a review when awk is mawk ([#2362](https://github.com/evanharmon1/harmon-init/issues/2362)) ([a5c8d71](https://github.com/evanharmon1/harmon-init/commit/a5c8d719e243aca439ce156ceb56b2ae5b0b5283))
* **template:** stop naming a test in test-tasks.sh that the template never ships ([#2373](https://github.com/evanharmon1/harmon-init/issues/2373)) ([587dbbb](https://github.com/evanharmon1/harmon-init/commit/587dbbb63b9d7a9a1f52baaba0488aca612eeddf)), refs [#1242](https://github.com/evanharmon1/harmon-init/issues/1242)
* **tests:** run the merge-guard cases without a new interpreter for each ([#2354](https://github.com/evanharmon1/harmon-init/issues/2354)) ([54ad58d](https://github.com/evanharmon1/harmon-init/commit/54ad58dceb6f2fa0c8f06c9a5401665968429b20))

## [5.27.0](https://github.com/evanharmon1/harmon-init/compare/v5.26.0...v5.27.0) (2026-12-24)


### Features

* **ci:** report failed default-branch and scheduled runs in one issue ([#2348](https://github.com/evanharmon1/harmon-init/issues/2348)) ([7094ca0](https://github.com/evanharmon1/harmon-init/commit/7094ca07a7f53d218e5e32331e030e9b89702572))


### Bug Fixes

* **codex-review:** print the reasoning effort Codex reports for each run ([#2347](https://github.com/evanharmon1/harmon-init/issues/2347)) ([acde83d](https://github.com/evanharmon1/harmon-init/commit/acde83de9cc6f1ea78d364383417e45cb53c62fd))
* **template:** stop the CI parity test from failing at random on a correct workflow ([#2351](https://github.com/evanharmon1/harmon-init/issues/2351)) ([30a5aea](https://github.com/evanharmon1/harmon-init/commit/30a5aea2e8a98247a728d52da90015080932a2a4))
* **template:** sync harmon-devkit skills to v0.86.0 ([#2316](https://github.com/evanharmon1/harmon-init/issues/2316)) ([7578b34](https://github.com/evanharmon1/harmon-init/commit/7578b34fffcebcc052aeca699419c29ced873e71))

## [5.26.0](https://github.com/evanharmon1/harmon-init/compare/v5.25.0...v5.26.0) (2026-12-24)


### Features

* **agent-registry:** register Opus 5.6 and Sonnet 5.6 as the current Claude versions ([#2341](https://github.com/evanharmon1/harmon-init/issues/2341)) ([d85154d](https://github.com/evanharmon1/harmon-init/commit/d85154d14b6b3cd8d1586d80f2e4938bdd2753c2))
* **ci:** judge each landing commit in the release-title and closing guards ([#2318](https://github.com/evanharmon1/harmon-init/issues/2318)) ([56903d4](https://github.com/evanharmon1/harmon-init/commit/56903d4b6087f6d6b8680475b1777ad6ae368365))
* **ci:** run build, test and security workflows for pull requests into batch branches ([#2317](https://github.com/evanharmon1/harmon-init/issues/2317)) ([09ac932](https://github.com/evanharmon1/harmon-init/commit/09ac9325c378667c5f482c81b59685b6719a9e78))
* **devflow-policy:** check .devflow.toml in every generated repository that vendors the skills ([#2328](https://github.com/evanharmon1/harmon-init/issues/2328)) ([5f39126](https://github.com/evanharmon1/harmon-init/commit/5f391261f516f4c584eac6c274d00723584b2a62))
* **labels:** rename the gauntlet area to review and add the integration area ([#2329](https://github.com/evanharmon1/harmon-init/issues/2329)) ([6f4345a](https://github.com/evanharmon1/harmon-init/commit/6f4345a3563fb60b0e5eea0b55c3ea7ec8f16ef8))


### Bug Fixes

* **agent-registry:** recognize a clean Claude review and tighten finder validation ([#2337](https://github.com/evanharmon1/harmon-init/issues/2337)) ([625a103](https://github.com/evanharmon1/harmon-init/commit/625a1031b6509bb3bd7312c7fa0be30fb59fa5f1))
* **codex-review:** include the scoped diff in the review prompt ([#2323](https://github.com/evanharmon1/harmon-init/issues/2323)) ([8941083](https://github.com/evanharmon1/harmon-init/commit/8941083961d06279146304154c2d023a60abc7d6))
* **codex:** move the shipped Codex model pins off retired and unlisted ids ([#2342](https://github.com/evanharmon1/harmon-init/issues/2342)) ([96b7f66](https://github.com/evanharmon1/harmon-init/commit/96b7f66384804e175026e25cd5fcee3e0c1968b9))
* **labels:** define the stage and activity labels the dev-flow skill writes ([#2322](https://github.com/evanharmon1/harmon-init/issues/2322)) ([e280636](https://github.com/evanharmon1/harmon-init/commit/e2806369cf12e9fcc0968f4a7f90e3786e6495b8))
* **project-automation:** move cards to done only when the work reaches the default branch ([#2344](https://github.com/evanharmon1/harmon-init/issues/2344)) ([9226b29](https://github.com/evanharmon1/harmon-init/commit/9226b29f0a8f90a4d51c79a2501ebdd855a2e8bf))
* **project-management:** say how an implementer model outside the registry is recorded ([#2325](https://github.com/evanharmon1/harmon-init/issues/2325)) ([3ca092c](https://github.com/evanharmon1/harmon-init/commit/3ca092c4a85065e7ef7b240c9899a8bd8eed8895))
* **template:** raise the domutils security floor for GHSA-42h4-gpjh-8xhf ([#2327](https://github.com/evanharmon1/harmon-init/issues/2327)) ([6d546c4](https://github.com/evanharmon1/harmon-init/commit/6d546c47ef48def35d77d6004d46973cf53a9d7b)), refs [#2326](https://github.com/evanharmon1/harmon-init/issues/2326)
* **template:** stop naming script paths that generated repositories do not have ([#2330](https://github.com/evanharmon1/harmon-init/issues/2330)) ([b11e346](https://github.com/evanharmon1/harmon-init/commit/b11e346813859a8a637ad008d1c13debefa25b70))
* **template:** stop shipping the policy conformance files without their runner ([#2338](https://github.com/evanharmon1/harmon-init/issues/2338)) ([220d91f](https://github.com/evanharmon1/harmon-init/commit/220d91f193de69438e41c68c7cdf3bc617b2f237))


### Performance Improvements

* **hooks:** skip the pre-push template test when it already passed on the same tree ([#2345](https://github.com/evanharmon1/harmon-init/issues/2345)) ([750aeda](https://github.com/evanharmon1/harmon-init/commit/750aedadf4e07b5abf211148f4d35da476f407c7))

## [5.25.0](https://github.com/evanharmon1/harmon-init/compare/v5.24.0...v5.25.0) (2026-12-21)


### Features

* **devflow-guide:** bring the schema v3 section into the template dev-flow guide ([#2313](https://github.com/evanharmon1/harmon-init/issues/2313)) ([3a9674b](https://github.com/evanharmon1/harmon-init/commit/3a9674b5277129c1fcdc4828199901d887948620)), refs [#2301](https://github.com/evanharmon1/harmon-init/issues/2301)
* **devflow-policy:** render the full-gate run budget and concurrency keys in the template policy, schema, guide and agent instructions ([#2311](https://github.com/evanharmon1/harmon-init/issues/2311)) ([812601f](https://github.com/evanharmon1/harmon-init/commit/812601f201f2bb8057cca279ada16a26e8d976ef)), refs [#2291](https://github.com/evanharmon1/harmon-init/issues/2291)

## [5.24.0](https://github.com/evanharmon1/harmon-init/compare/v5.23.0...v5.24.0) (2026-12-21)


### Features

* **devflow-policy:** render the session-defaults table in the template policy, schema, guide and agent instructions ([#2307](https://github.com/evanharmon1/harmon-init/issues/2307)) ([d7d8a37](https://github.com/evanharmon1/harmon-init/commit/d7d8a37f8fc7cbf7b4f0904743bb0cfa1e4b0c2b)), refs [#2290](https://github.com/evanharmon1/harmon-init/issues/2290)
* **devflow:** rename the bottom model tier from local to micro ([#2305](https://github.com/evanharmon1/harmon-init/issues/2305)) ([6447f34](https://github.com/evanharmon1/harmon-init/commit/6447f34404d4f717b5220cd9cd20ccfb2067da99))


### Bug Fixes

* **devcontainer:** update shared image to 82c1fcac ([#2302](https://github.com/evanharmon1/harmon-init/issues/2302)) ([18fe6fc](https://github.com/evanharmon1/harmon-init/commit/18fe6fcc1c73fe41789188312ef7ac1bcaa436eb))
* enforce Astra 6.3 registration and flag Ubuntu digest age checks ([#2303](https://github.com/evanharmon1/harmon-init/issues/2303)) ([86f20ab](https://github.com/evanharmon1/harmon-init/commit/86f20abf9e8e5fb214432ef5c7c6f55096da552d))
* **template:** sync harmon-devkit skills to v0.84.0 ([#2308](https://github.com/evanharmon1/harmon-init/issues/2308)) ([92b74a2](https://github.com/evanharmon1/harmon-init/commit/92b74a2acb7133652f5aef802b7c8bc9c87e1fa8))

## [5.23.0](https://github.com/evanharmon1/harmon-init/compare/v5.22.9...v5.23.0) (2026-12-20)


### Features

* **agent-registry:** add finder kinds, CLI ids, version lifecycle states and per-version efforts ([#2281](https://github.com/evanharmon1/harmon-init/issues/2281)) ([faca3d2](https://github.com/evanharmon1/harmon-init/commit/faca3d23a13133bfcd83265a66f10cea6cb6899b))
* **agent-registry:** refresh the model inventory to the December 2026 vendor line-ups ([#2288](https://github.com/evanharmon1/harmon-init/issues/2288)) ([cc15f4f](https://github.com/evanharmon1/harmon-init/commit/cc15f4f68740ccb1fe6251af81f8be50889671a5))
* **deps:** automate verified shfmt upgrades and formatting migrations ([#2252](https://github.com/evanharmon1/harmon-init/issues/2252)) ([50eeb0e](https://github.com/evanharmon1/harmon-init/commit/50eeb0ee01a94579bc1620fe011786f45c2613a0))
* **deps:** update Node and both Linux checksums from signed manifests ([#2239](https://github.com/evanharmon1/harmon-init/issues/2239)) ([629f3ce](https://github.com/evanharmon1/harmon-init/commit/629f3ce61f01c2891585f6cef4377e95cc294b85))
* **dev-loop:** replace the integrate glyph and extend the stage ledger legend ([#2286](https://github.com/evanharmon1/harmon-init/issues/2286)) ([bbff926](https://github.com/evanharmon1/harmon-init/commit/bbff9264bb820904048365d18732f694da7f1955))


### Bug Fixes

* **ci:** update Lighthouse to 13.8.0 and align the retention contract ([#2278](https://github.com/evanharmon1/harmon-init/issues/2278)) ([6e1b6be](https://github.com/evanharmon1/harmon-init/commit/6e1b6becb6b2791b8147762f2d8729b07ee5e52b))
* **deps:** handle missing Renovate timestamps for Ubuntu digest updates ([#2295](https://github.com/evanharmon1/harmon-init/issues/2295)) ([9fa0af2](https://github.com/evanharmon1/harmon-init/commit/9fa0af2201e389e054bcc77ea8696e897c83729d))
* **deps:** harden shfmt update verification and migration previews ([#2265](https://github.com/evanharmon1/harmon-init/issues/2265)) ([e1d755a](https://github.com/evanharmon1/harmon-init/commit/e1d755a2e6a83a8a25a88745bdf2bc9100ae2103))
* **deps:** render exact release tags for pinned GitHub Actions ([#2251](https://github.com/evanharmon1/harmon-init/issues/2251)) ([2f4c504](https://github.com/evanharmon1/harmon-init/commit/2f4c504c526120e4cc4d33beb6afe5776bdf2276))
* **deps:** report shfmt validation failures with safe file context ([#2271](https://github.com/evanharmon1/harmon-init/issues/2271)) ([c128fd3](https://github.com/evanharmon1/harmon-init/commit/c128fd3374bef8a5ed9c74bc8624aa486b512be4))
* **deps:** update shfmt to v3.15.0 ([#2258](https://github.com/evanharmon1/harmon-init/issues/2258)) ([f100ed7](https://github.com/evanharmon1/harmon-init/commit/f100ed7dc8dcf46782cbf7d322d50aa961d4efd9))
* **deps:** verify Node updater PR identity before skipping a release ([#2248](https://github.com/evanharmon1/harmon-init/issues/2248)) ([4319ab9](https://github.com/evanharmon1/harmon-init/commit/4319ab91e907761bfba4a1faae8283f974ab263e))
* **devcontainer:** surface git pull failures and use GH_TOKEN fallback in init-env.sh ([#2224](https://github.com/evanharmon1/harmon-init/issues/2224)) ([ebd6a37](https://github.com/evanharmon1/harmon-init/commit/ebd6a37534262b597a43f987c47f7f07652cbd5a))
* **devcontainer:** update shared image to 052197e6 ([#2277](https://github.com/evanharmon1/harmon-init/issues/2277)) ([176cc19](https://github.com/evanharmon1/harmon-init/commit/176cc1943af03cce7bb9c7aec1ce722807f68731))
* **devcontainer:** update shared image to 2f4c504c ([#2246](https://github.com/evanharmon1/harmon-init/issues/2246)) ([079589b](https://github.com/evanharmon1/harmon-init/commit/079589b16d4c0bda79f63d26a03e01b0447b5692))
* **devcontainer:** update shared image to eaea6e9a ([#2283](https://github.com/evanharmon1/harmon-init/issues/2283)) ([cf5cf08](https://github.com/evanharmon1/harmon-init/commit/cf5cf08b3a78f0a35a9d6273d2eb636103410e52))
* **devcontainer:** update shared image to ef6c266d ([#2262](https://github.com/evanharmon1/harmon-init/issues/2262)) ([0fb323e](https://github.com/evanharmon1/harmon-init/commit/0fb323e17d67c71d45d8bc19766ad3cbced32ecb))
* **tasks:** prefer node_modules/.bin/commitlint in Taskfile and commit hooks ([#2238](https://github.com/evanharmon1/harmon-init/issues/2238)) ([abc4e29](https://github.com/evanharmon1/harmon-init/commit/abc4e2921946cc939e1edb176d4088a1526abea3))
* **tasks:** stream sync:devkit-release logs live under output: group ([#2244](https://github.com/evanharmon1/harmon-init/issues/2244)) ([0c29fa7](https://github.com/evanharmon1/harmon-init/commit/0c29fa74c042d74530b9c300b325f23a76fe6b8f))
* **template:** sync harmon-devkit skills to v0.81.1 ([#2242](https://github.com/evanharmon1/harmon-init/issues/2242)) ([5dd312c](https://github.com/evanharmon1/harmon-init/commit/5dd312c77a21b64d3db83efd6dd80c96fab8628e))
* **template:** sync harmon-devkit skills to v0.82.0 ([#2259](https://github.com/evanharmon1/harmon-init/issues/2259)) ([dd6c323](https://github.com/evanharmon1/harmon-init/commit/dd6c3237a684ea309802f13778298f1c7f76511d))
* **template:** sync harmon-devkit skills to v0.82.1 ([#2292](https://github.com/evanharmon1/harmon-init/issues/2292)) ([c8e43fb](https://github.com/evanharmon1/harmon-init/commit/c8e43fb29a326af0c37d6a63a94becfcd6545718))
* **template:** sync harmon-devkit skills to v0.83.0 ([#2298](https://github.com/evanharmon1/harmon-init/issues/2298)) ([a4be9f9](https://github.com/evanharmon1/harmon-init/commit/a4be9f91c5d2c42f6b5d46f910c64d821fecf40b))
* **tests:** reap background watcher in timeout-direct-child.sh ([#2247](https://github.com/evanharmon1/harmon-init/issues/2247)) ([deaaea4](https://github.com/evanharmon1/harmon-init/commit/deaaea4364bd7cdf9270e665afff816903fdcf30))

## [5.22.9](https://github.com/evanharmon1/harmon-init/compare/v5.22.8...v5.22.9) (2026-12-16)


### Bug Fixes

* **devcontainer:** isolate stale Python interpreter fixtures in smoke test ([2f6c0d9](https://github.com/evanharmon1/harmon-init/commit/2f6c0d9ceed99d3d959e34ff270dbcd12ef66ae5)), closes [#2229](https://github.com/evanharmon1/harmon-init/issues/2229)
* isolate stale Python interpreter fixtures in devcontainer smoke tests ([#2230](https://github.com/evanharmon1/harmon-init/issues/2230)) ([2f6c0d9](https://github.com/evanharmon1/harmon-init/commit/2f6c0d9ceed99d3d959e34ff270dbcd12ef66ae5))

## [5.22.8](https://github.com/evanharmon1/harmon-init/compare/v5.22.7...v5.22.8) (2026-12-16)


### Bug Fixes

* **skills-shfmt:** verify the formatter checksum with any SHA-256 tool ([#2227](https://github.com/evanharmon1/harmon-init/issues/2227)) ([d7abf06](https://github.com/evanharmon1/harmon-init/commit/d7abf06470482f43cb3a57d73674456f00142741))

## [5.22.7](https://github.com/evanharmon1/harmon-init/compare/v5.22.6...v5.22.7) (2026-12-15)


### Bug Fixes

* **agent-registry:** allow several current versions per model line and add Astra 6.3 ([#2225](https://github.com/evanharmon1/harmon-init/issues/2225)) ([b2d4d50](https://github.com/evanharmon1/harmon-init/commit/b2d4d50487339ddb7d3d047fbf9328e613ea1a2f))
* **template:** sync harmon-devkit skills to v0.80.1 ([#2220](https://github.com/evanharmon1/harmon-init/issues/2220)) ([079db8d](https://github.com/evanharmon1/harmon-init/commit/079db8dc1c7361f4998200339c3e440e5a36ff5c))

## [5.22.6](https://github.com/evanharmon1/harmon-init/compare/v5.22.5...v5.22.6) (2026-12-14)


### Bug Fixes

* correct shared automation and agent instruction contracts ([#2187](https://github.com/evanharmon1/harmon-init/issues/2187)) ([bab5d8b](https://github.com/evanharmon1/harmon-init/commit/bab5d8b2d735922b8f8e945a2984909f9874d7df))
* **devcontainer:** update shared image to 16fbccb2 ([#2216](https://github.com/evanharmon1/harmon-init/issues/2216)) ([b729fae](https://github.com/evanharmon1/harmon-init/commit/b729fae49ab363f3b5457ecc4aa97a632b9e9896))
* **template:** preserve recovery state and validate automation contracts ([#2205](https://github.com/evanharmon1/harmon-init/issues/2205)) ([30200a2](https://github.com/evanharmon1/harmon-init/commit/30200a23345a465a199df7ad653c9edb714d1ff9))
* verify skills sync candidates before publishing downstream PRs ([#2219](https://github.com/evanharmon1/harmon-init/issues/2219)) ([8e67fcb](https://github.com/evanharmon1/harmon-init/commit/8e67fcb7df7d5a91814fb67d2fff50d3607a6a07))

## [5.22.5](https://github.com/evanharmon1/harmon-init/compare/v5.22.4...v5.22.5) (2026-12-07)


### Bug Fixes

* **devcontainer:** update shared image to a3189d25 ([#2177](https://github.com/evanharmon1/harmon-init/issues/2177)) ([060c95a](https://github.com/evanharmon1/harmon-init/commit/060c95a9861e54bf2fb85b471e045271fc78154b))
* update devcontainer tool pins ([#2164](https://github.com/evanharmon1/harmon-init/issues/2164)) ([c27da0f](https://github.com/evanharmon1/harmon-init/commit/c27da0f2794df42a809b3a34cdef8398a02e6916))
* update ShellCheck and isolate formatter upgrades ([#2165](https://github.com/evanharmon1/harmon-init/issues/2165)) ([a3189d2](https://github.com/evanharmon1/harmon-init/commit/a3189d25b5ed084853ec227885b91c0a191f68a8))

## [5.22.4](https://github.com/evanharmon1/harmon-init/compare/v5.22.3...v5.22.4) (2026-12-04)


### Bug Fixes

* **claim-release:** align test-claim-release-merged.sh with devkit v0.77.0 ([#2159](https://github.com/evanharmon1/harmon-init/issues/2159)) ([be469d3](https://github.com/evanharmon1/harmon-init/commit/be469d393a941f4f182e77e6871bfe22aa4aebdf))
* **template:** mirror the stage:integration cleanup in claim-release ([#2158](https://github.com/evanharmon1/harmon-init/issues/2158)) ([7c18b98](https://github.com/evanharmon1/harmon-init/commit/7c18b98e2e0ed8f577d4d71af44862b940e5eb52))
* **template:** sync harmon-devkit skills to v0.77.0 ([#2162](https://github.com/evanharmon1/harmon-init/issues/2162)) ([a7f58c3](https://github.com/evanharmon1/harmon-init/commit/a7f58c3f1904b571fecc4f8207272801b6ed90cc))

## [5.22.3](https://github.com/evanharmon1/harmon-init/compare/v5.22.2...v5.22.3) (2026-12-04)


### Bug Fixes

* **lint:** keep yamllint out of untracked .git/ run records ([#2153](https://github.com/evanharmon1/harmon-init/issues/2153)) ([faabfd6](https://github.com/evanharmon1/harmon-init/commit/faabfd686f42d7db4716c85e5ff99bff5ce5d66a)), closes [#2151](https://github.com/evanharmon1/harmon-init/issues/2151)
* **template:** raise the ws security floor for GHSA-37g9-w4hg-h9qr ([#2154](https://github.com/evanharmon1/harmon-init/issues/2154)) ([54cf3fa](https://github.com/evanharmon1/harmon-init/commit/54cf3fa3266467288dd312b39748e33a552c05bf)), closes [#2152](https://github.com/evanharmon1/harmon-init/issues/2152)

## [5.22.2](https://github.com/evanharmon1/harmon-init/compare/v5.22.1...v5.22.2) (2026-11-29)


### Bug Fixes

* **devcontainer:** update shared image to 2f533589 ([#2148](https://github.com/evanharmon1/harmon-init/issues/2148)) ([52c7654](https://github.com/evanharmon1/harmon-init/commit/52c76545c0f0ddd077141842ee4c23b531478160))
* **devcontainer:** update shared image to a62b3480 ([#2141](https://github.com/evanharmon1/harmon-init/issues/2141)) ([0e5b657](https://github.com/evanharmon1/harmon-init/commit/0e5b657ab8c0670a413422f2383214d93021b03e))

## [5.22.1](https://github.com/evanharmon1/harmon-init/compare/v5.22.0...v5.22.1) (2026-11-25)


### Bug Fixes

* **setup-remote:** keep the supervisor-death stand-in alive until the test releases it ([#2133](https://github.com/evanharmon1/harmon-init/issues/2133)) ([#2134](https://github.com/evanharmon1/harmon-init/issues/2134)) ([378001a](https://github.com/evanharmon1/harmon-init/commit/378001a2b41aa8d6cf6d4f6f11955b6c0b0adfb3))

## [5.22.0](https://github.com/evanharmon1/harmon-init/compare/v5.21.0...v5.22.0) (2026-11-25)


### Features

* **deps:** opt Node pilots into the shared Renovate preset ([#2130](https://github.com/evanharmon1/harmon-init/issues/2130)) ([7e3291a](https://github.com/evanharmon1/harmon-init/commit/7e3291ae9c75a2133063830614e7f5a3ecdf6190))


### Bug Fixes

* **devcontainer:** update shared image to 3461a6e2 ([#2082](https://github.com/evanharmon1/harmon-init/issues/2082)) ([ecef1cd](https://github.com/evanharmon1/harmon-init/commit/ecef1cd24432bd9b1a126bc4e572543f4ba3ef55))
* **devcontainer:** update shared image to fa9196b2 ([#2131](https://github.com/evanharmon1/harmon-init/issues/2131)) ([d4dbaea](https://github.com/evanharmon1/harmon-init/commit/d4dbaea5f51dc21ec5b32db54259212077499940))
* **setup-remote:** make the real-deadline test independent of host load ([#2127](https://github.com/evanharmon1/harmon-init/issues/2127)) ([3b6262b](https://github.com/evanharmon1/harmon-init/commit/3b6262b41e29f615acc7ed1e8b1c16fd1dc60a72))
* **toolchain:** check the rendered YAML of covered template pins ([#2125](https://github.com/evanharmon1/harmon-init/issues/2125)) ([c003cc5](https://github.com/evanharmon1/harmon-init/commit/c003cc5ae9b4847b9578528524e2baa78900717c))

## [5.21.0](https://github.com/evanharmon1/harmon-init/compare/v5.20.0...v5.21.0) (2026-11-23)


### Features

* **agent-registry:** refresh model lines and versions across families ([#2101](https://github.com/evanharmon1/harmon-init/issues/2101)) ([83d0a15](https://github.com/evanharmon1/harmon-init/commit/83d0a15e35d6c63d3fa814b8acee0ffbab1f5f8d))
* **checklist:** classify the live-ruleset required-checks item as fleet-approval ([#2102](https://github.com/evanharmon1/harmon-init/issues/2102)) ([e9eb8d5](https://github.com/evanharmon1/harmon-init/commit/e9eb8d5ac5fdc38d131ebafc1ccb77ee469dd3f0))
* **ci:** audit required merge checks across the fleet and record the per-profile set ([#2104](https://github.com/evanharmon1/harmon-init/issues/2104)) ([560da06](https://github.com/evanharmon1/harmon-init/commit/560da06e7700ffe2380bccf04305e0121f2c38d4))
* **toolchain:** cover multi-step template workflow pins with a per-step floor check ([#2114](https://github.com/evanharmon1/harmon-init/issues/2114)) ([129d420](https://github.com/evanharmon1/harmon-init/commit/129d4207940ed57f1d235b812c3936481061b62c))
* **toolchain:** declare per-release toolchain floors and check template pins against them ([#2107](https://github.com/evanharmon1/harmon-init/issues/2107)) ([dff6ad1](https://github.com/evanharmon1/harmon-init/commit/dff6ad13a382fdb74979bfdff854d2767495336e))


### Bug Fixes

* **agent-registry:** record Fable 5.2 as the current Fable version ([#2090](https://github.com/evanharmon1/harmon-init/issues/2090)) ([7f40cd2](https://github.com/evanharmon1/harmon-init/commit/7f40cd27ae293b4ddc136d74d8804712522f3c02))
* **ci:** skip project-automation on Dependabot-actor pull requests ([#2088](https://github.com/evanharmon1/harmon-init/issues/2088)) ([cce3b74](https://github.com/evanharmon1/harmon-init/commit/cce3b7488f892c5034a73e2a9db4d5799adbdeca))
* **copier:** model the repository owner kind explicitly instead of inferring it from github_org ([#2094](https://github.com/evanharmon1/harmon-init/issues/2094)) ([c72911e](https://github.com/evanharmon1/harmon-init/commit/c72911e3712ba4541da1a1b534da48f890b8ccf1))
* **copier:** require 9.8.0 for template copy and update ([#2112](https://github.com/evanharmon1/harmon-init/issues/2112)) ([9c165d1](https://github.com/evanharmon1/harmon-init/commit/9c165d140dced6d62629047f397261ee1da59c9d))
* **devcontainer:** skip env files and pipes in the smoke-isolation fixture copy ([#2084](https://github.com/evanharmon1/harmon-init/issues/2084)) ([108d540](https://github.com/evanharmon1/harmon-init/commit/108d540f6a46d5e91025e0d8e183f3481a1ea4f4))
* **lint:** lint only tracked Markdown by default ([#2085](https://github.com/evanharmon1/harmon-init/issues/2085)) ([fc2d88d](https://github.com/evanharmon1/harmon-init/commit/fc2d88d8dc14bdd35213516b95649972a1216450))
* **renovate:** migrate dependencyDashboard and bump the validator to 44.239.1 ([#2079](https://github.com/evanharmon1/harmon-init/issues/2079)) ([a4a34fe](https://github.com/evanharmon1/harmon-init/commit/a4a34fedbbf784407396c3b7082cbd300b05100f))
* **renovate:** migrate dependencyDashboard to its object form with validator 44.239.1 ([a4a34fe](https://github.com/evanharmon1/harmon-init/commit/a4a34fedbbf784407396c3b7082cbd300b05100f))
* **review:** calibrate the severity scale with P1 and P2 examples ([#2086](https://github.com/evanharmon1/harmon-init/issues/2086)) ([b3515a0](https://github.com/evanharmon1/harmon-init/commit/b3515a0298e9e412eceb698b1e68a3605232696f))
* **review:** record the accepted limits of the review guideline surfaces ([#2096](https://github.com/evanharmon1/harmon-init/issues/2096)) ([64eae81](https://github.com/evanharmon1/harmon-init/commit/64eae81b8f4114615c50bf5e954093988c92de2f))
* **test:** portable stat in git-ownership test so task verify passes on macOS ([#2117](https://github.com/evanharmon1/harmon-init/issues/2117)) ([e2a183d](https://github.com/evanharmon1/harmon-init/commit/e2a183d5cbf2e144b0a119f575b9a6f51b803f0d))
* **toolchain:** accept the real forms of the node, task and pnpm floor pins ([#2119](https://github.com/evanharmon1/harmon-init/issues/2119)) ([672ab55](https://github.com/evanharmon1/harmon-init/commit/672ab55446ebaae84d161e75f6cb357057e333f3))

## [5.20.0](https://github.com/evanharmon1/harmon-init/compare/v5.19.0...v5.20.0) (2026-11-17)


### Features

* **agent-registry:** add Gemini 4 Carbon and Hydrogen and antigravity efforts ([6de2c2e](https://github.com/evanharmon1/harmon-init/commit/6de2c2ecec80b29465d8117dff4533da60d274b6))
* **agent-registry:** add Gemini 4 Carbon and Hydrogen and the antigravity efforts ladder ([#2054](https://github.com/evanharmon1/harmon-init/issues/2054)) ([6de2c2e](https://github.com/evanharmon1/harmon-init/commit/6de2c2ecec80b29465d8117dff4533da60d274b6))
* **audit:** keep a standing GitHub configuration status issue ([#2060](https://github.com/evanharmon1/harmon-init/issues/2060)) ([eaed0d7](https://github.com/evanharmon1/harmon-init/commit/eaed0d7ce5412319d4ed4f2e53846f5b64362c3f))
* **review:** add the standardize review-scope profile to the canonical guidelines ([cff4cda](https://github.com/evanharmon1/harmon-init/commit/cff4cda4ed660afe1e79ac5e31a07b1855ae43e7)), closes [#1834](https://github.com/evanharmon1/harmon-init/issues/1834)
* **review:** add the standardize review-scope profile to the canonical review guidelines ([#2076](https://github.com/evanharmon1/harmon-init/issues/2076)) ([cff4cda](https://github.com/evanharmon1/harmon-init/commit/cff4cda4ed660afe1e79ac5e31a07b1855ae43e7))
* **review:** render default reviewer guidelines on every review surface ([#2073](https://github.com/evanharmon1/harmon-init/issues/2073)) ([fadeec6](https://github.com/evanharmon1/harmon-init/commit/fadeec6aa3aad784d9181563ed1e9c67f195e887))


### Bug Fixes

* **deps:** keep quotes out of regex-managed Renovate version captures ([#2068](https://github.com/evanharmon1/harmon-init/issues/2068)) ([c2e0dc9](https://github.com/evanharmon1/harmon-init/commit/c2e0dc971e5a3d60715ae6691bf44bc3b532913a)), closes [#1963](https://github.com/evanharmon1/harmon-init/issues/1963)
* **devcontainer:** update shared image to 6018a312 ([#2072](https://github.com/evanharmon1/harmon-init/issues/2072)) ([afe3fb4](https://github.com/evanharmon1/harmon-init/commit/afe3fb47c6b5cd82559b70cc395347bc35d78a5e))
* **remote-env:** close the SessionStart worker gaps left by [#1671](https://github.com/evanharmon1/harmon-init/issues/1671) ([#2065](https://github.com/evanharmon1/harmon-init/issues/2065)) ([6bec659](https://github.com/evanharmon1/harmon-init/commit/6bec6591ecb3578c38028d32427b25994c16ae5d))
* **remote-env:** join YAML sequence items under a command key in the remote Codex policy guard ([#2056](https://github.com/evanharmon1/harmon-init/issues/2056)) ([7f7d72a](https://github.com/evanharmon1/harmon-init/commit/7f7d72abb8d9cb25d6cba13edcc6ccd9786f4dfc))
* **review:** accept confirmed Codex reasoning levels ([08025a1](https://github.com/evanharmon1/harmon-init/commit/08025a1e0aad506b3f3db088f6e6ec8559413252)), closes [#2052](https://github.com/evanharmon1/harmon-init/issues/2052)
* **review:** accept confirmed Codex reasoning levels in the review wrapper and registry ([#2066](https://github.com/evanharmon1/harmon-init/issues/2066)) ([08025a1](https://github.com/evanharmon1/harmon-init/commit/08025a1e0aad506b3f3db088f6e6ec8559413252))
* **review:** let codex-review.sh take resolved model and reasoning ([b46a046](https://github.com/evanharmon1/harmon-init/commit/b46a046e235ed6a2f941f8544b67e40cae2efeb4)), closes [#1958](https://github.com/evanharmon1/harmon-init/issues/1958)
* **review:** let codex-review.sh take the model a run resolves ([#2049](https://github.com/evanharmon1/harmon-init/issues/2049)) ([b46a046](https://github.com/evanharmon1/harmon-init/commit/b46a046e235ed6a2f941f8544b67e40cae2efeb4))
* **review:** parse the shared review guidelines block in one place ([#2078](https://github.com/evanharmon1/harmon-init/issues/2078)) ([7a52d7e](https://github.com/evanharmon1/harmon-init/commit/7a52d7eb185368b0de15ef215512ced748c28eab))
* **template:** allow repo-owned lint tool registration ([#2050](https://github.com/evanharmon1/harmon-init/issues/2050)) ([7a2580b](https://github.com/evanharmon1/harmon-init/commit/7a2580bd7ea94e37cfbb082eedf9977de6a01e29)), closes [#2016](https://github.com/evanharmon1/harmon-init/issues/2016)
* **template:** close toolchain registry validation gaps ([#2057](https://github.com/evanharmon1/harmon-init/issues/2057)) ([04777fb](https://github.com/evanharmon1/harmon-init/commit/04777fb8c596a37d4f7a12816a5cfab2becb1253)), closes [#2053](https://github.com/evanharmon1/harmon-init/issues/2053)
* **template:** describe the weekly schedule in the sync workflow header ([#2048](https://github.com/evanharmon1/harmon-init/issues/2048)) ([484c4a0](https://github.com/evanharmon1/harmon-init/commit/484c4a0f1c0d00a010c07517279bdd9502baac50)), closes [#2004](https://github.com/evanharmon1/harmon-init/issues/2004)
* **tests:** stop the reconcile-toolchain test depending on elapsed time ([bf49659](https://github.com/evanharmon1/harmon-init/commit/bf49659cecdb246dc3950ba6ddc734d56e34e7a6)), closes [#2069](https://github.com/evanharmon1/harmon-init/issues/2069)
* **tests:** stop the reconcile-toolchain test failing on a wall-clock deadline under load ([#2077](https://github.com/evanharmon1/harmon-init/issues/2077)) ([bf49659](https://github.com/evanharmon1/harmon-init/commit/bf49659cecdb246dc3950ba6ddc734d56e34e7a6))

## [5.19.0](https://github.com/evanharmon1/harmon-init/compare/v5.18.2...v5.19.0) (2026-11-11)


### Features

* **agents:** approve proved read-only gh api calls in the merge guard ([#2038](https://github.com/evanharmon1/harmon-init/issues/2038)) ([95163b1](https://github.com/evanharmon1/harmon-init/commit/95163b1d2bff32d0415e204dfbdd375a9bcaf179))
* **devcontainer:** install herdr-core for the Herdr desktop app ([#2039](https://github.com/evanharmon1/harmon-init/issues/2039)) ([0c68c3f](https://github.com/evanharmon1/harmon-init/commit/0c68c3fe762796f04d87dd0b53b69e2ff1dafa2f))


### Bug Fixes

* **deps:** rebase behind Renovate PRs and catch bot PRs up with the rebase checkbox ([#2015](https://github.com/evanharmon1/harmon-init/issues/2015)) ([561d731](https://github.com/evanharmon1/harmon-init/commit/561d731b11a3fd3a50af9935aad39b7865d9dbe0))
* **deps:** update devcontainer ([#1997](https://github.com/evanharmon1/harmon-init/issues/1997)) ([8be3fd9](https://github.com/evanharmon1/harmon-init/commit/8be3fd9df1b0f94db1b71ec4073a16f7deafadd4))
* **deps:** validate Renovate hold metadata in .github/renovate.json ([#2028](https://github.com/evanharmon1/harmon-init/issues/2028)) ([999df07](https://github.com/evanharmon1/harmon-init/commit/999df070b2e2cf2ce8e6eb61cc0ed7b672594d17))
* **devcontainer:** update shared image to 8be3fd9d ([#2043](https://github.com/evanharmon1/harmon-init/issues/2043)) ([0e074e9](https://github.com/evanharmon1/harmon-init/commit/0e074e9c17478bca3376f6b56ae7915f29482031))
* **renovate:** hold the Node runtime major in the template Renovate config ([#2017](https://github.com/evanharmon1/harmon-init/issues/2017)) ([f2c815c](https://github.com/evanharmon1/harmon-init/commit/f2c815c15e88e93be514927ddcd60c763bedf4f8))
* **template:** mirror the corrected Greptile terminal-signal profile ([#2044](https://github.com/evanharmon1/harmon-init/issues/2044)) ([8e933bc](https://github.com/evanharmon1/harmon-init/commit/8e933bcc006bad20eb2dfb86961c45791a03c57f))
* **template:** sync harmon-devkit skills to v0.69.0 ([#2042](https://github.com/evanharmon1/harmon-init/issues/2042)) ([7829401](https://github.com/evanharmon1/harmon-init/commit/782940110df8d76e602a48d044b525be240ab417))
* **worktree:** create lane branches without a default-branch upstream ([#2034](https://github.com/evanharmon1/harmon-init/issues/2034)) ([0d72b6e](https://github.com/evanharmon1/harmon-init/commit/0d72b6e8cc34cb14fe520e35e96966085f319126))

## [5.18.2](https://github.com/evanharmon1/harmon-init/compare/v5.18.1...v5.18.2) (2026-11-09)


### Bug Fixes

* bound captured timeout calls on uutils coreutils (ubuntu-26.04) ([#2020](https://github.com/evanharmon1/harmon-init/issues/2020)) ([98e4e8d](https://github.com/evanharmon1/harmon-init/commit/98e4e8d5a524911a3c6a0c45f95b39d1cb84c73a))

## [5.18.1](https://github.com/evanharmon1/harmon-init/compare/v5.18.0...v5.18.1) (2026-11-08)


### Bug Fixes

* **template:** sync harmon-devkit skills to v0.68.0 ([#2002](https://github.com/evanharmon1/harmon-init/issues/2002)) ([ae84673](https://github.com/evanharmon1/harmon-init/commit/ae84673491728ec3301ab7ae1268e16b2b760494))

## [5.18.0](https://github.com/evanharmon1/harmon-init/compare/v5.17.0...v5.18.0) (2026-11-07)


### Features

* **deps:** publish shared Renovate policy preset ([#1957](https://github.com/evanharmon1/harmon-init/issues/1957)) ([71d5593](https://github.com/evanharmon1/harmon-init/commit/71d5593915950dd2ed328559e2549bd58322686c))
* **deps:** report dependency-maintenance proxies and age ([#1948](https://github.com/evanharmon1/harmon-init/issues/1948)) ([e9843fd](https://github.com/evanharmon1/harmon-init/commit/e9843fdb957e55628f7f895ead1a6330b2606696))
* **github:** audit classified GitHub configuration read-only ([#1968](https://github.com/evanharmon1/harmon-init/issues/1968)) ([9e9f315](https://github.com/evanharmon1/harmon-init/commit/9e9f3152b5d767840ccfb57b821eea974057d121))
* **review:** configure base-pinned review guidelines ([#1986](https://github.com/evanharmon1/harmon-init/issues/1986)) ([d8a0eb1](https://github.com/evanharmon1/harmon-init/commit/d8a0eb16e50264c3e713cd2b7e50ddb4d93edd2a))


### Bug Fixes

* **ci:** recover once from malformed pnpm store indexes ([#1987](https://github.com/evanharmon1/harmon-init/issues/1987)) ([fc5b8f8](https://github.com/evanharmon1/harmon-init/commit/fc5b8f8e930c51ab9ec1b02f408669dc91c2d159))
* close image digest inventory gaps ([#1969](https://github.com/evanharmon1/harmon-init/issues/1969)) ([d9e893c](https://github.com/evanharmon1/harmon-init/commit/d9e893c0e86278335e3a0906a111d145f6748148)), closes [#1947](https://github.com/evanharmon1/harmon-init/issues/1947)
* cover merge-guard prerequisites and fixture gaps ([#2000](https://github.com/evanharmon1/harmon-init/issues/2000)) ([78e1b7a](https://github.com/evanharmon1/harmon-init/commit/78e1b7a734bcada4ab8b4187fc66eebb393e1961))
* **deps:** group non-major lockfile updates by ecosystem ([#1980](https://github.com/evanharmon1/harmon-init/issues/1980)) ([1203362](https://github.com/evanharmon1/harmon-init/commit/1203362275ef6754f82c5cf2f1b12c392963a5e2))
* **deps:** handle malformed maintenance timeline entries ([#1978](https://github.com/evanharmon1/harmon-init/issues/1978)) ([2b2c77c](https://github.com/evanharmon1/harmon-init/commit/2b2c77c36a6e3dd3bb496f4d4a604b7be5a7c71b))
* **deps:** handle malformed timeline identities ([#1984](https://github.com/evanharmon1/harmon-init/issues/1984)) ([0e0142c](https://github.com/evanharmon1/harmon-init/commit/0e0142c9f7c0866b837edae18bc0c64ea5e3b3b5))
* **deps:** harden dependency maintenance report failures ([#1972](https://github.com/evanharmon1/harmon-init/issues/1972)) ([77ac9e5](https://github.com/evanharmon1/harmon-init/commit/77ac9e538df002ff5f0015b735819d7548c9c294))
* **deps:** harden maintenance-report input and test isolation ([77ac9e5](https://github.com/evanharmon1/harmon-init/commit/77ac9e538df002ff5f0015b735819d7548c9c294))
* **deps:** record and lint compatibility holds ([#1988](https://github.com/evanharmon1/harmon-init/issues/1988)) ([6ec4ef7](https://github.com/evanharmon1/harmon-init/commit/6ec4ef7099fba4b8333c5509850f85a9a15ac608))
* **deps:** update dependency anthropics/claude-code-action to v1.0.267 ([#1889](https://github.com/evanharmon1/harmon-init/issues/1889)) ([9f07396](https://github.com/evanharmon1/harmon-init/commit/9f07396a082c24e550bc5afe3665e05c7b1b752c))
* **deps:** update devcontainer ([#1894](https://github.com/evanharmon1/harmon-init/issues/1894)) ([9ce5af5](https://github.com/evanharmon1/harmon-init/commit/9ce5af5a095b750900c67eca6c390fc3aafb7dce))
* **devcontainer:** update shared image to 3065ef00 ([#1944](https://github.com/evanharmon1/harmon-init/issues/1944)) ([3ef476a](https://github.com/evanharmon1/harmon-init/commit/3ef476af6d35cf07327b8b66c7f94b30669d5c4e))
* **devcontainer:** update shared image to d9e893c0 ([#1971](https://github.com/evanharmon1/harmon-init/issues/1971)) ([e20c65d](https://github.com/evanharmon1/harmon-init/commit/e20c65da56a4187df2605a0791792d0e6a780e1c))
* **git-merge-guard:** preserve target diagnostics and constrain sync proofs ([#1991](https://github.com/evanharmon1/harmon-init/issues/1991)) ([a7581d6](https://github.com/evanharmon1/harmon-init/commit/a7581d6614d5b260c259f4fdea35e06af2caea29))
* handle sibling repository fetch edge cases ([#1965](https://github.com/evanharmon1/harmon-init/issues/1965)) ([421dbdc](https://github.com/evanharmon1/harmon-init/commit/421dbdc00807bc88efdcb529983fdc3709e2b561))
* pair Astro compiler with its compatible Emnapi runtime ([#1983](https://github.com/evanharmon1/harmon-init/issues/1983)) ([7e79e6e](https://github.com/evanharmon1/harmon-init/commit/7e79e6efb4c483b4a0e102a6e6fb2201c553b861))
* preserve JSON producer status in merge-guard fixtures ([#1985](https://github.com/evanharmon1/harmon-init/issues/1985)) ([58360a9](https://github.com/evanharmon1/harmon-init/commit/58360a998cbcec805e25c6ebe9f0645fc20ec7dc))
* scan Claude hook scripts for remote Codex credentials ([#1964](https://github.com/evanharmon1/harmon-init/issues/1964)) ([3204e4c](https://github.com/evanharmon1/harmon-init/commit/3204e4cd3e6cf0689d7abb8376b0fc79da7cdbc0))
* **template:** sync harmon-devkit skills to v0.67.0 ([#1954](https://github.com/evanharmon1/harmon-init/issues/1954)) ([ae49b50](https://github.com/evanharmon1/harmon-init/commit/ae49b508c86d9e9855ac0c2d7c3310cf7cb27f3c))
* **tests:** bound setup fixture Git discovery ([#1976](https://github.com/evanharmon1/harmon-init/issues/1976)) ([53fa05b](https://github.com/evanharmon1/harmon-init/commit/53fa05ba6004345fbb63f8547321055a6cc277ab))
* **tests:** isolate Git maintenance in fixture repositories ([#1962](https://github.com/evanharmon1/harmon-init/issues/1962)) ([3951c62](https://github.com/evanharmon1/harmon-init/commit/3951c6293109ef05239936cf2f5cbeb34cbf6504))

## [5.17.0](https://github.com/evanharmon1/harmon-init/compare/v5.16.0...v5.17.0) (2026-11-05)


### Features

* **copier:** make identity and org answers overridable per repo ([#1955](https://github.com/evanharmon1/harmon-init/issues/1955)) ([7bdbf81](https://github.com/evanharmon1/harmon-init/commit/7bdbf818ce582e08075af4e65d3a31854398ea9a))
* **devcontainer:** add host rebuild task ([#1833](https://github.com/evanharmon1/harmon-init/issues/1833)) ([#1951](https://github.com/evanharmon1/harmon-init/issues/1951)) ([d3cf40d](https://github.com/evanharmon1/harmon-init/commit/d3cf40d407c7a2bd13a60023ede181c0ffaaa6f5))


### Bug Fixes

* keep shared image digests paired with version bumps ([#1946](https://github.com/evanharmon1/harmon-init/issues/1946)) ([b06472d](https://github.com/evanharmon1/harmon-init/commit/b06472d8015b10f3251b3bac5e031456f3121faf)), closes [#1824](https://github.com/evanharmon1/harmon-init/issues/1824)
* **remote-env:** keep the pinned toolchain first on PATH in login shells ([#1956](https://github.com/evanharmon1/harmon-init/issues/1956)) ([3065ef0](https://github.com/evanharmon1/harmon-init/commit/3065ef00ff843071ef6a188f8b3adf4db7e76528))
* **ruleset:** render merge_queue rule only when available ([#1733](https://github.com/evanharmon1/harmon-init/issues/1733)) ([#1945](https://github.com/evanharmon1/harmon-init/issues/1945)) ([14e5e2b](https://github.com/evanharmon1/harmon-init/commit/14e5e2bdbf6a0c4a6c2d9e1e809f4ab05242e3f3))
* **template:** run standardize reviews with the merge-base render-bundle.sh verifier ([#1950](https://github.com/evanharmon1/harmon-init/issues/1950)) ([2f3d5b7](https://github.com/evanharmon1/harmon-init/commit/2f3d5b706e7e6b8c06b5ab873ac88ddee330f39b))

## [5.16.0](https://github.com/evanharmon1/harmon-init/compare/v5.15.1...v5.16.0) (2026-11-04)


### Features

* **tasks:** ship task setup:ruleset so a required check reaches live rulesets ([#1929](https://github.com/evanharmon1/harmon-init/issues/1929)) ([e9a145c](https://github.com/evanharmon1/harmon-init/commit/e9a145ccb90c782bf9ca72a19e67708b12f1ca59))
* **template:** render one dev-flow finder per enabled reviewer and add parked/merge-ready labels ([#1928](https://github.com/evanharmon1/harmon-init/issues/1928)) ([45f162a](https://github.com/evanharmon1/harmon-init/commit/45f162ac8d9ac116e17ee7a3b33ae1c8a741301f))


### Bug Fixes

* **devcontainer:** keep the smoke-isolation test independent of uv wording, ambient settings and PATH ([#1936](https://github.com/evanharmon1/harmon-init/issues/1936)) ([ded96ce](https://github.com/evanharmon1/harmon-init/commit/ded96cee41e7d56a0cc60bfcd5b2ba7d9091c5ad))
* **devcontainer:** update shared image to 612e2153 ([#1910](https://github.com/evanharmon1/harmon-init/issues/1910)) ([878ef6f](https://github.com/evanharmon1/harmon-init/commit/878ef6f9ab81231db0f1c1aee038789643d2cef9))
* **remote-env:** keep the pinned toolchain first on PATH and never write through platform symlinks ([#1943](https://github.com/evanharmon1/harmon-init/issues/1943)) ([2a4d451](https://github.com/evanharmon1/harmon-init/commit/2a4d451559e95849b755710c55b809ea12d01272))
* **template:** align review handoff guidance ([#1934](https://github.com/evanharmon1/harmon-init/issues/1934)) ([7d23684](https://github.com/evanharmon1/harmon-init/commit/7d23684103d6f2a7c4d52be9d473245c5ed9e3a5))
* **template:** give the claim-release fixture's closing links a repository identity ([#1937](https://github.com/evanharmon1/harmon-init/issues/1937)) ([7ec14f7](https://github.com/evanharmon1/harmon-init/commit/7ec14f77d02f96043625acc5b86d0bfd4823323f)), closes [#1372](https://github.com/evanharmon1/harmon-init/issues/1372)
* **template:** keep test:result-schemas green under devkit v0.66.0 authenticated receipts ([#1942](https://github.com/evanharmon1/harmon-init/issues/1942)) ([4c415bd](https://github.com/evanharmon1/harmon-init/commit/4c415bd7b69452dc0691beb3cd909ac6e54f94db))
* **test:** stop hook-descendant inheriting hook-deadline's 0.1s timeout stub ([#1938](https://github.com/evanharmon1/harmon-init/issues/1938)) ([f5db6d8](https://github.com/evanharmon1/harmon-init/commit/f5db6d83abcc93490ca2bd49d301e4bedbfab725)), closes [#1935](https://github.com/evanharmon1/harmon-init/issues/1935)

## [5.15.1](https://github.com/evanharmon1/harmon-init/compare/v5.15.0...v5.15.1) (2026-11-03)


### Bug Fixes

* **ci:** bound disposable workflow artifact retention ([#1922](https://github.com/evanharmon1/harmon-init/issues/1922)) ([e119de8](https://github.com/evanharmon1/harmon-init/commit/e119de897e448f69b207f19cc51e289c0040c1f1))
* **ci:** make the remote-bootstrap posture proof a required check and close the PR 1440 residuals ([#1918](https://github.com/evanharmon1/harmon-init/issues/1918)) ([0bd0287](https://github.com/evanharmon1/harmon-init/commit/0bd02879dcb3e7a61ee7bd338e91f1968f15e031))
* **devcontainer:** close five robustness gaps in the remote bootstrap installers ([#1927](https://github.com/evanharmon1/harmon-init/issues/1927)) ([612e215](https://github.com/evanharmon1/harmon-init/commit/612e2153266c08213df3c4fd6dc8ffab017982c9))
* Isolate Python environments between devcontainer smoke runs ([#1924](https://github.com/evanharmon1/harmon-init/issues/1924)) ([23624c2](https://github.com/evanharmon1/harmon-init/commit/23624c22aed489347b84f513590c9b30f17e26e5)), closes [#1916](https://github.com/evanharmon1/harmon-init/issues/1916)
* **remote-env:** stop the SessionStart hook from killing in-flight setup at its deadline ([#1925](https://github.com/evanharmon1/harmon-init/issues/1925)) ([2c3c4b7](https://github.com/evanharmon1/harmon-init/commit/2c3c4b7ab36fe0bd1abbceb2cc18b3faebf30b11))
* **skills:** prevent incompatible consumer skills sync ([#1921](https://github.com/evanharmon1/harmon-init/issues/1921)) ([091958e](https://github.com/evanharmon1/harmon-init/commit/091958e3e679269209f8cecb243d5b8255998d67))

## [5.15.0](https://github.com/evanharmon1/harmon-init/compare/v5.14.0...v5.15.0) (2026-11-02)


### Features

* **coderabbit:** review on request by default; adopters switch on their next copier update ([#1912](https://github.com/evanharmon1/harmon-init/issues/1912)) ([7b60cf1](https://github.com/evanharmon1/harmon-init/commit/7b60cf1c97d35462445b13851d9a94a6d82ef3e9))
* **copier:** mark security-sensitive questions in copier.yml ([#1887](https://github.com/evanharmon1/harmon-init/issues/1887)) ([3e2999e](https://github.com/evanharmon1/harmon-init/commit/3e2999ed52c5d24d250a2148ba4d74eac33cca90))
* **ruleset:** reconcile repository merge settings in setup:github ([#1896](https://github.com/evanharmon1/harmon-init/issues/1896)) ([43fb6e7](https://github.com/evanharmon1/harmon-init/commit/43fb6e73ce2f9829a7380b6502be65d3c180d6a3))


### Bug Fixes

* **codex-review:** support trusted external review runners ([#1892](https://github.com/evanharmon1/harmon-init/issues/1892)) ([ca18da0](https://github.com/evanharmon1/harmon-init/commit/ca18da057ddaadf43d98151550acd2ddd623fe0a))
* **registry:** preserve Sol 5.6 as retired ([#1901](https://github.com/evanharmon1/harmon-init/issues/1901)) ([f0cb16d](https://github.com/evanharmon1/harmon-init/commit/f0cb16df25fc366fb44437e866f35f084ff75784))
* **registry:** register Terra 6.1 and retire 5.6 ([#1902](https://github.com/evanharmon1/harmon-init/issues/1902)) ([4287ea9](https://github.com/evanharmon1/harmon-init/commit/4287ea981749030b6db998818da3d9224a85fca4))
* **remote-env:** reconcile gate-checked tool versions against the checkout's pins at session start ([#1907](https://github.com/evanharmon1/harmon-init/issues/1907)) ([6bd1df2](https://github.com/evanharmon1/harmon-init/commit/6bd1df279636eb75d5f16e4092debab865f3508e))
* **remote-env:** unshallow the checkout during remote-session preparation ([#1915](https://github.com/evanharmon1/harmon-init/issues/1915)) ([f900331](https://github.com/evanharmon1/harmon-init/commit/f9003319b20290c236c96ab28d5514b8efb873b9))
* **status:** render the GitHub section when gh auth status is a false negative behind a proxy ([#1909](https://github.com/evanharmon1/harmon-init/issues/1909)) ([66ac9c5](https://github.com/evanharmon1/harmon-init/commit/66ac9c5b487858aeff242594e6ebd9268378d4c9))

## [5.14.0](https://github.com/evanharmon1/harmon-init/compare/v5.13.3...v5.14.0) (2026-10-31)


### Features

* **checklist:** mark every CHECKLIST item with its reconcile class ([#1883](https://github.com/evanharmon1/harmon-init/issues/1883)) ([b8ead96](https://github.com/evanharmon1/harmon-init/commit/b8ead9647df5f74dca615a9e2b586c907ebd269f))
* **devcontainer:** surface image staleness at session start and bake Dockerfile digest ([#1884](https://github.com/evanharmon1/harmon-init/issues/1884)) ([55bc127](https://github.com/evanharmon1/harmon-init/commit/55bc1279753afe18ccef1b5ca6a5d97b3dab5a34))
* **devflow:** render the fleet breadth and run profiles in the template policy ([#1876](https://github.com/evanharmon1/harmon-init/issues/1876)) ([1ba8158](https://github.com/evanharmon1/harmon-init/commit/1ba81587fb186ba6e1c0896b32a0c4842c1fbce6)), closes [#1864](https://github.com/evanharmon1/harmon-init/issues/1864)
* **labels:** define the slated label for slate membership ([#1859](https://github.com/evanharmon1/harmon-init/issues/1859)) ([23ce231](https://github.com/evanharmon1/harmon-init/commit/23ce231d33ec5b8f7e49d47cd4632fe2831bf6a7))
* **release:** declare the minimum harmon-devkit skills pin each release requires ([#1870](https://github.com/evanharmon1/harmon-init/issues/1870)) ([c0914ce](https://github.com/evanharmon1/harmon-init/commit/c0914ce6aba53574915a53bfe9330a30d3c43d4e))
* **review:** add the standardize review profile to the template review runner ([#1875](https://github.com/evanharmon1/harmon-init/issues/1875)) ([aa936ac](https://github.com/evanharmon1/harmon-init/commit/aa936ac2c36e66613932f6b5b40812f09d15154a)), closes [#1862](https://github.com/evanharmon1/harmon-init/issues/1862)


### Bug Fixes

* **agent-registry:** add the codex-cloud trigger fields the vendored readiness gate requires ([#1865](https://github.com/evanharmon1/harmon-init/issues/1865)) ([2c48509](https://github.com/evanharmon1/harmon-init/commit/2c48509ef782507679c5ac348e978afe90df0844)), closes [#1861](https://github.com/evanharmon1/harmon-init/issues/1861)
* **agents:** remove the never-terminate-a-process hard rule ([#1863](https://github.com/evanharmon1/harmon-init/issues/1863)) ([a36a674](https://github.com/evanharmon1/harmon-init/commit/a36a6742fef232e8e27831fbe9310f0c5fe18b1e))
* **audit:** accept disabled dismissal restriction ([#1885](https://github.com/evanharmon1/harmon-init/issues/1885)) ([abde550](https://github.com/evanharmon1/harmon-init/commit/abde550ef8736aed057c4285f858ce5b1f5a0328))
* **git-merge-guard:** ask before a pull-request approval in CLI, REST, and GraphQL forms ([#1880](https://github.com/evanharmon1/harmon-init/issues/1880)) ([7865302](https://github.com/evanharmon1/harmon-init/commit/786530209c79a30b2a04a838ba9f57e082194c12))
* **git-merge-guard:** ask on gh evasion forms and evaluator assembly ([#1881](https://github.com/evanharmon1/harmon-init/issues/1881)) ([87b04be](https://github.com/evanharmon1/harmon-init/commit/87b04be548b14fa88f399616a2692a647014c6a6))
* **git-merge-guard:** gate gh merges and default-branch pushes ([#1856](https://github.com/evanharmon1/harmon-init/issues/1856)) ([012fc59](https://github.com/evanharmon1/harmon-init/commit/012fc59581ae7645190885496b47d5b261771a45))
* **git-merge-guard:** silence evaluator payloads proved to be literal reads ([#1866](https://github.com/evanharmon1/harmon-init/issues/1866)) ([0006f82](https://github.com/evanharmon1/harmon-init/commit/0006f826c463f9c22aee45444abf732ac26f7eb6))
* **git-merge-guard:** tighten evaluator-proof wording after [#1866](https://github.com/evanharmon1/harmon-init/issues/1866) ([#1882](https://github.com/evanharmon1/harmon-init/issues/1882)) ([d7a9728](https://github.com/evanharmon1/harmon-init/commit/d7a972881cfc286230424f31f079aeb1265ccb8d))
* **labels:** refuse implicit human label adoption ([#1886](https://github.com/evanharmon1/harmon-init/issues/1886)) ([8bc3cf8](https://github.com/evanharmon1/harmon-init/commit/8bc3cf82a991a5e71ae47eb9a07fa48510c28c0d))
* **template:** render the CI app bypass in the version-tag creation ruleset ([#1852](https://github.com/evanharmon1/harmon-init/issues/1852)) ([38e64ae](https://github.com/evanharmon1/harmon-init/commit/38e64ae426ee052505d763b2116b3250edd32a57))
* **template:** serve the paired needs-review cleanup reads in the claim-release test ([#1872](https://github.com/evanharmon1/harmon-init/issues/1872)) ([6c1e133](https://github.com/evanharmon1/harmon-init/commit/6c1e133cdce546f5c4afb08a70bcf500dd73ab73)), closes [#1854](https://github.com/evanharmon1/harmon-init/issues/1854)
* **template:** sync harmon-devkit skills to v0.65.0 ([#1874](https://github.com/evanharmon1/harmon-init/issues/1874)) ([0f65a7c](https://github.com/evanharmon1/harmon-init/commit/0f65a7c7e0670b5d9b2e8bc0a683d67473778bd9))
* **template:** use canonical result validator ([#1888](https://github.com/evanharmon1/harmon-init/issues/1888)) ([2e08477](https://github.com/evanharmon1/harmon-init/commit/2e08477fa4c84339b1bc82242d16faf0eaa8ffba))
* **tests:** check every policy-named finder against the gate rules in test-agent-registry ([#1878](https://github.com/evanharmon1/harmon-init/issues/1878)) ([97773b9](https://github.com/evanharmon1/harmon-init/commit/97773b924a5e98c749b7f93139c2dde5cd6c42cd)), closes [#1867](https://github.com/evanharmon1/harmon-init/issues/1867)

## [5.13.3](https://github.com/evanharmon1/harmon-init/compare/v5.13.2...v5.13.3) (2026-10-27)


### Bug Fixes

* **template:** sync harmon-devkit skills to v0.64.0 ([#1850](https://github.com/evanharmon1/harmon-init/issues/1850)) ([9e9e2ef](https://github.com/evanharmon1/harmon-init/commit/9e9e2ef1e7d8be5b7976b8898c4cda41f55ef3b1))

## [5.13.2](https://github.com/evanharmon1/harmon-init/compare/v5.13.1...v5.13.2) (2026-10-27)


### Bug Fixes

* **docs:** scope the codex-cli max evidence to the CLI version and dates observed ([#1846](https://github.com/evanharmon1/harmon-init/issues/1846)) ([ba15e61](https://github.com/evanharmon1/harmon-init/commit/ba15e616a6f8b1c1eb686b7f7101c9793cf2cb5e))
* **git-merge-guard:** stay silent on verified fast-forward catch-ups ([#1848](https://github.com/evanharmon1/harmon-init/issues/1848)) ([1baa33d](https://github.com/evanharmon1/harmon-init/commit/1baa33d3204b48938907eccb862963d96335468d))
* **template:** sweep the Task command-bearing shapes the grep-q guard never scans ([#1841](https://github.com/evanharmon1/harmon-init/issues/1841)) ([c7b6cef](https://github.com/evanharmon1/harmon-init/commit/c7b6cefc9368c8b963e00c997d5bf2268255b672))

## [5.13.1](https://github.com/evanharmon1/harmon-init/compare/v5.13.0...v5.13.1) (2026-10-26)


### Bug Fixes

* **scripts:** eliminate the session cleanup pipefail flake ([#1813](https://github.com/evanharmon1/harmon-init/issues/1813)) ([2fd85fb](https://github.com/evanharmon1/harmon-init/commit/2fd85fbd23d5fb2d59cc22a834f8dc5b436779d3))
* **security:** isolate Semgrep from Python 3.15 stack limits ([#1802](https://github.com/evanharmon1/harmon-init/issues/1802)) ([3e43d99](https://github.com/evanharmon1/harmon-init/commit/3e43d994bcecef01711953af7670da1556f58e3e))
* **tests:** publish complete bootstrap argument captures ([#1803](https://github.com/evanharmon1/harmon-init/issues/1803)) ([cc263f4](https://github.com/evanharmon1/harmon-init/commit/cc263f4730f537291970208b77ed51ffc908882a))

## [5.13.0](https://github.com/evanharmon1/harmon-init/compare/v5.12.0...v5.13.0) (2026-10-26)


### Features

* **dev-loop:** define live PR handoff and merge queue ([#1794](https://github.com/evanharmon1/harmon-init/issues/1794)) ([8e9d3ce](https://github.com/evanharmon1/harmon-init/commit/8e9d3ceb28f3f0b26b9f2633177178b96aad31a1))


### Bug Fixes

* **ci:** clear needs-review whenever a delivery PR ends ([#1797](https://github.com/evanharmon1/harmon-init/issues/1797)) ([3705f4d](https://github.com/evanharmon1/harmon-init/commit/3705f4d8633e047a5c4253c544b57810f0bc0a17))
* **deps:** update devcontainer ([#1720](https://github.com/evanharmon1/harmon-init/issues/1720)) ([b1229e9](https://github.com/evanharmon1/harmon-init/commit/b1229e9d85873c21a21f318ba6d5074eb381af64))
* **devcontainer:** update shared image to 385c0f41 ([#1793](https://github.com/evanharmon1/harmon-init/issues/1793)) ([881f4ff](https://github.com/evanharmon1/harmon-init/commit/881f4fff4360fac88b5ca73504231e08d4e11e83))
* **template:** flag flow-sequence cmds and cover inline commands in the grep-q guard ([#1819](https://github.com/evanharmon1/harmon-init/issues/1819)) ([3291ea8](https://github.com/evanharmon1/harmon-init/commit/3291ea8478922e31acc8cec77f04acbe873440bb)), closes [#1817](https://github.com/evanharmon1/harmon-init/issues/1817)
* **template:** gate build-test mentions in the multicore docs and correct the ADR range ([#1811](https://github.com/evanharmon1/harmon-init/issues/1811)) ([ca165c0](https://github.com/evanharmon1/harmon-init/commit/ca165c0ad53f1ab6521b344bc7fe5463eaa2637f))
* **template:** give the grep-q pipe guard a self-test ([#1815](https://github.com/evanharmon1/harmon-init/issues/1815)) ([86aaf50](https://github.com/evanharmon1/harmon-init/commit/86aaf50b4ddfcf098b927214bdcf03a165f9f47f))
* **template:** keep line breaks after inline block tags under trim_blocks ([#1818](https://github.com/evanharmon1/harmon-init/issues/1818)) ([b20ba07](https://github.com/evanharmon1/harmon-init/commit/b20ba073227b5b60a5c8b1ba3eda0ee1438a1f30))
* **template:** pass an explicit pnpm 11 --fix mode in security-audit-fix.sh ([#1814](https://github.com/evanharmon1/harmon-init/issues/1814)) ([71bc8ed](https://github.com/evanharmon1/harmon-init/commit/71bc8ed54e87a2a9ea86b29721956273f3d68cca))
* **template:** raise the undici security floors for GHSA-xjj6-f33q-929c ([#1808](https://github.com/evanharmon1/harmon-init/issues/1808)) ([ac81fbb](https://github.com/evanharmon1/harmon-init/commit/ac81fbb472b90c87e36695eec3c28f6ecc881236))
* **template:** sync harmon-devkit skills to v0.63.0 ([#1798](https://github.com/evanharmon1/harmon-init/issues/1798)) ([af35f11](https://github.com/evanharmon1/harmon-init/commit/af35f119ef969620922e930da1fb60a341bd7e51))
* **template:** sync harmon-devkit skills to v0.63.1 ([#1821](https://github.com/evanharmon1/harmon-init/issues/1821)) ([f4abce0](https://github.com/evanharmon1/harmon-init/commit/f4abce04789c038dfdc1ffdb5866c1e55a932034))

## [5.12.0](https://github.com/evanharmon1/harmon-init/compare/v5.11.0...v5.12.0) (2026-10-23)


### Features

* **ci:** route core-scaling jobs to a MULTICORE_RUNS_ON class ([#1783](https://github.com/evanharmon1/harmon-init/issues/1783)) ([a8e1980](https://github.com/evanharmon1/harmon-init/commit/a8e19804433e321fe93da3441aa1d60aa4dd5fcb))


### Bug Fixes

* **devcontainer:** update shared image to df47298d ([#1779](https://github.com/evanharmon1/harmon-init/issues/1779)) ([09a7b4c](https://github.com/evanharmon1/harmon-init/commit/09a7b4c075fdc7ab2fa0a7f76dc4c91f9aa7c917))
* **template:** sync harmon-devkit skills to v0.60.0 ([#1788](https://github.com/evanharmon1/harmon-init/issues/1788)) ([8d0401e](https://github.com/evanharmon1/harmon-init/commit/8d0401e1b09244390b2d2074d26dd0f6ff54ccc4))

## [5.11.0](https://github.com/evanharmon1/harmon-init/compare/v5.10.0...v5.11.0) (2026-10-22)


### Features

* **template:** add an opt-in Greptile config that turns off automatic reviews ([#1780](https://github.com/evanharmon1/harmon-init/issues/1780)) ([63987a1](https://github.com/evanharmon1/harmon-init/commit/63987a11c4789879a7af476b4ced62feb6a288e9))


### Bug Fixes

* **template:** close the docs-only classifier follow-ups from [#1755](https://github.com/evanharmon1/harmon-init/issues/1755) ([#1764](https://github.com/evanharmon1/harmon-init/issues/1764)) ([2eda8e3](https://github.com/evanharmon1/harmon-init/commit/2eda8e3d2292b7489e2b0df3c35e79ef29c16ff3))
* **template:** exercise failed Tier writes without vendored skills ([#1760](https://github.com/evanharmon1/harmon-init/issues/1760)) ([ce782ce](https://github.com/evanharmon1/harmon-init/commit/ce782cedd1ffd05851e272c6d3e3e6405e727333))
* **template:** extend the grep-q pipe guard to images/ and convert its sites ([#1776](https://github.com/evanharmon1/harmon-init/issues/1776)) ([df47298](https://github.com/evanharmon1/harmon-init/commit/df47298d393decd21192f521d96ade4e1eba2556))
* **template:** keep a successful Claude review green when it exceeds the turn cap ([#1775](https://github.com/evanharmon1/harmon-init/issues/1775)) ([56d193e](https://github.com/evanharmon1/harmon-init/commit/56d193e66d889ffaab7eb6b45a06781a9c3c4f30))
* **template:** label the preview's deployed merge commit and test the comment annotators ([#1768](https://github.com/evanharmon1/harmon-init/issues/1768)) ([b4dc0a3](https://github.com/evanharmon1/harmon-init/commit/b4dc0a3c30eb763d9aebe7910961cf2d929f501a))
* **template:** make test-closing-keywords pass under macOS bash 3.2 ([#1762](https://github.com/evanharmon1/harmon-init/issues/1762)) ([547666f](https://github.com/evanharmon1/harmon-init/commit/547666f87847f3f0542d9338f94800a4f96fee2f))
* **template:** remove producer-into-grep-q pipelines that flake under pipefail ([#1771](https://github.com/evanharmon1/harmon-init/issues/1771)) ([54ae7f1](https://github.com/evanharmon1/harmon-init/commit/54ae7f1ee053ffe020f8c2dd512af68ccebb4dda)), closes [#1759](https://github.com/evanharmon1/harmon-init/issues/1759)

## [5.10.0](https://github.com/evanharmon1/harmon-init/compare/v5.9.0...v5.10.0) (2026-10-20)


### Features

* **ci:** specify runner routing classes and the four RUNS_ON variables ([#1737](https://github.com/evanharmon1/harmon-init/issues/1737)) ([6824dff](https://github.com/evanharmon1/harmon-init/commit/6824dffcfe91cfe63e2a5d0ad01805eee39a0201))
* **setup-github:** reconcile the four routing variables and refuse a self-hosted isolated value ([#1740](https://github.com/evanharmon1/harmon-init/issues/1740)) ([193e272](https://github.com/evanharmon1/harmon-init/commit/193e27243809cceba82e54d3becd436845b95ec8))
* **taskfile:** run test:suite members in parallel behind a serial knob ([#1738](https://github.com/evanharmon1/harmon-init/issues/1738)) ([657410f](https://github.com/evanharmon1/harmon-init/commit/657410f3e2460c13686819c0bffbefc2c2ed899a))
* **template:** cache Playwright browsers on cache-allowed jobs ([#1757](https://github.com/evanharmon1/harmon-init/issues/1757)) ([82a906b](https://github.com/evanharmon1/harmon-init/commit/82a906b587a63a271bc54674d7e17dcbcd1f11c7))
* **template:** render the four routing classes into every generated workflow ([#1747](https://github.com/evanharmon1/harmon-init/issues/1747)) ([b616333](https://github.com/evanharmon1/harmon-init/commit/b61633357dc255d683b68fdfe35bc7f58b004c71))
* **template:** skip app gates on docs-only pull requests under a fail-closed classifier ([#1755](https://github.com/evanharmon1/harmon-init/issues/1755)) ([21d01cc](https://github.com/evanharmon1/harmon-init/commit/21d01ccc629d3b6520d4e334d50e25474729c4a7))
* **template:** split the build lint job into one job per Taskfile gate ([#1754](https://github.com/evanharmon1/harmon-init/issues/1754)) ([2c6484a](https://github.com/evanharmon1/harmon-init/commit/2c6484abc9d63813cb676b05719adc7da7d8daa1))


### Bug Fixes

* **devcontainer:** update shared image to b6163335 ([#1753](https://github.com/evanharmon1/harmon-init/issues/1753)) ([1b1b7e2](https://github.com/evanharmon1/harmon-init/commit/1b1b7e2cb7e7c1cea31e13f91923948d3aca0ffd))
* **registry:** list max among codex-cli reasoning efforts ([#1746](https://github.com/evanharmon1/harmon-init/issues/1746)) ([561da21](https://github.com/evanharmon1/harmon-init/commit/561da21a25a051f09729863d57b9df5ceb02a660))
* **template:** isolate gh scopes bootstrap test fixtures ([#1758](https://github.com/evanharmon1/harmon-init/issues/1758)) ([00cb2da](https://github.com/evanharmon1/harmon-init/commit/00cb2da5ad01fe103540586b0edf55d8ef4ce7a5))
* **template:** ship a task groom target that runs the vendored groom wrapper ([#1722](https://github.com/evanharmon1/harmon-init/issues/1722)) ([9ef7a0a](https://github.com/evanharmon1/harmon-init/commit/9ef7a0aedc424f7d1d4225a669c20d617fc868ca))
* **template:** sync harmon-devkit skills to v0.59.0 ([#1750](https://github.com/evanharmon1/harmon-init/issues/1750)) ([edbcaca](https://github.com/evanharmon1/harmon-init/commit/edbcaca636dd056148d5ad39bacba2b207a3bd96))
* **test:** isolate test-bot-autonomy fixtures from host HARMON_BOT_AUTONOMY_* variables ([#1724](https://github.com/evanharmon1/harmon-init/issues/1724)) ([9e4e368](https://github.com/evanharmon1/harmon-init/commit/9e4e368a1eac2133e6cf3b5267b31ede7fbc185c))

## [5.9.0](https://github.com/evanharmon1/harmon-init/compare/v5.8.2...v5.9.0) (2026-10-16)


### Features

* **agent-registry:** add Gemini 4 Argon model line ([#1707](https://github.com/evanharmon1/harmon-init/issues/1707)) ([a7188ad](https://github.com/evanharmon1/harmon-init/commit/a7188ad9cfaa200c1777e0e7eb670eb27237af0e))


### Bug Fixes

* **github:** keep issue-field descriptions within GitHub's 100-character cap ([#1705](https://github.com/evanharmon1/harmon-init/issues/1705)) ([70df71d](https://github.com/evanharmon1/harmon-init/commit/70df71d5eaa6c2736262244d3bc45e0172064de5))
* **template:** explain CodeQL default-setup clashes and skip Convex codegen without a deployment ([#1692](https://github.com/evanharmon1/harmon-init/issues/1692)) ([78829a2](https://github.com/evanharmon1/harmon-init/commit/78829a22308d4acdc8567df3561f1b7db58a256e))
* **template:** fail lint-shell when the local shellcheck differs from the version CI pins ([#1712](https://github.com/evanharmon1/harmon-init/issues/1712)) ([572ec3f](https://github.com/evanharmon1/harmon-init/commit/572ec3f020b927199d00edb8e809b92995e98776))
* **template:** let claude-implement read checks, statuses and Actions runs on private repos ([#1711](https://github.com/evanharmon1/harmon-init/issues/1711)) ([abff903](https://github.com/evanharmon1/harmon-init/commit/abff90339f237cb60af683b35611bc49f2b32893))
* **template:** mirror the dev-flow schemas when the harmon-devkit pin moves ([#1717](https://github.com/evanharmon1/harmon-init/issues/1717)) ([bde21cc](https://github.com/evanharmon1/harmon-init/commit/bde21cc53d3377b1568fa5176774fee6e458f6e4))
* **template:** sync harmon-devkit skills to v0.58.1 ([#1718](https://github.com/evanharmon1/harmon-init/issues/1718)) ([96472d1](https://github.com/evanharmon1/harmon-init/commit/96472d140d5fcbe14d00124c08a5df2c2c259ee9))

## [5.8.2](https://github.com/evanharmon1/harmon-init/compare/v5.8.1...v5.8.2) (2026-10-15)


### Bug Fixes

* **ci:** honor the job-private store on pnpm 10 ([#1703](https://github.com/evanharmon1/harmon-init/issues/1703)) ([9248f26](https://github.com/evanharmon1/harmon-init/commit/9248f2692b59da4c86ee37968eb1a47aa690923c))
* **claude:** raise the Claude workflow budgets and run every workflow at effort high ([#1698](https://github.com/evanharmon1/harmon-init/issues/1698)) ([cb0d28d](https://github.com/evanharmon1/harmon-init/commit/cb0d28d24f537e9b105fd086234f8d05f7db865c))
* **security:** let run-semgrep.sh run when uv's default tool/cache dirs are read-only ([#1699](https://github.com/evanharmon1/harmon-init/issues/1699)) ([2904549](https://github.com/evanharmon1/harmon-init/commit/290454907a41caea79de65d75016baac4acf964b))

## [5.8.1](https://github.com/evanharmon1/harmon-init/compare/v5.8.0...v5.8.1) (2026-10-15)


### Bug Fixes

* **schemas:** mirror the harmon-devkit v0.58.0 result schemas and validator ([#1678](https://github.com/evanharmon1/harmon-init/issues/1678)) ([4debdac](https://github.com/evanharmon1/harmon-init/commit/4debdaca991d03fdefa48db2dd152835dbc896f7))
* **security:** apply audit allowances across pnpm 10, 11 and 12 ([#1694](https://github.com/evanharmon1/harmon-init/issues/1694)) ([054f5bb](https://github.com/evanharmon1/harmon-init/commit/054f5bbfe161132695f398efa4011f76ead9ef9d))

## [5.8.0](https://github.com/evanharmon1/harmon-init/compare/v5.7.2...v5.8.0) (2026-10-14)


### Features

* **remote-env:** add a task that runs /web-setup with the bot token, failing closed ([#1667](https://github.com/evanharmon1/harmon-init/issues/1667)) ([97daeca](https://github.com/evanharmon1/harmon-init/commit/97daeca7441747197c8945a29299e208a9bf6755))
* **security:** add expiring allowances for unpatched dev-only advisories ([#1686](https://github.com/evanharmon1/harmon-init/issues/1686)) ([a773371](https://github.com/evanharmon1/harmon-init/commit/a773371f0cc93f3cd6713bad72df6642f7fead04))


### Bug Fixes

* **ci:** pin the project's task test step in the verify-ci-parity guard ([#1687](https://github.com/evanharmon1/harmon-init/issues/1687)) ([741da98](https://github.com/evanharmon1/harmon-init/commit/741da98cf67e97ca16e27ef39dcf233d3f6b522a))
* **devcontainer:** guard the shared image per platform and pin shellcheck 0.11.0 ([#1675](https://github.com/evanharmon1/harmon-init/issues/1675)) ([090ae99](https://github.com/evanharmon1/harmon-init/commit/090ae994adff27404e92ace204399e0d35a41d91))
* **devcontainer:** update shared image to 090ae994 ([#1682](https://github.com/evanharmon1/harmon-init/issues/1682)) ([ed8cb78](https://github.com/evanharmon1/harmon-init/commit/ed8cb78c2ae4c27ef170164ffbabba3e07585e0a))
* **devflow:** pin the unknown [stage.*] table refusal in the shared conformance corpus ([#1663](https://github.com/evanharmon1/harmon-init/issues/1663)) ([ccdda7a](https://github.com/evanharmon1/harmon-init/commit/ccdda7afeff49d0185363512cd1e38505fa986da))
* **hooks:** record why the git merge guard is allowlist-shaped and correct its docstring ([#1668](https://github.com/evanharmon1/harmon-init/issues/1668)) ([255fa0b](https://github.com/evanharmon1/harmon-init/commit/255fa0b1a6842237a36efd822ace40c2cbda2fac))
* **template:** fail closed without Homebrew and keep lane artefacts out of the lint gates ([#1679](https://github.com/evanharmon1/harmon-init/issues/1679)) ([c513519](https://github.com/evanharmon1/harmon-init/commit/c51351907dc26c8a333d868fe4fb88d4a3f7d1c6))
* **template:** sync harmon-devkit skills to v0.58.0 ([#1683](https://github.com/evanharmon1/harmon-init/issues/1683)) ([2c352c6](https://github.com/evanharmon1/harmon-init/commit/2c352c6653702fa32e2b55f3cf120f4c4ed6726a))

## [5.7.2](https://github.com/evanharmon1/harmon-init/compare/v5.7.1...v5.7.2) (2026-10-13)


### Bug Fixes

* **devcontainer:** update shared image to 0bf80044 ([#1657](https://github.com/evanharmon1/harmon-init/issues/1657)) ([70f88f2](https://github.com/evanharmon1/harmon-init/commit/70f88f2c1d79501136d27815b7406dae8804801b))

## [5.7.1](https://github.com/evanharmon1/harmon-init/compare/v5.7.0...v5.7.1) (2026-10-12)


### Bug Fixes

* **devcontainer:** update shared image to b75528a9 ([#1651](https://github.com/evanharmon1/harmon-init/issues/1651)) ([60c1116](https://github.com/evanharmon1/harmon-init/commit/60c11162efb3d0c62839dc22546c4d8a578aca74))
* **docs:** count Claude Code's read-only auto-approval in the herdr launch-grant rule ([#1646](https://github.com/evanharmon1/harmon-init/issues/1646)) ([1d61916](https://github.com/evanharmon1/harmon-init/commit/1d61916741f90aef839da82070494dd2117a1ddd))
* **docs:** state the template-owned floor refusal per release line ([#1645](https://github.com/evanharmon1/harmon-init/issues/1645)) ([80d18dd](https://github.com/evanharmon1/harmon-init/commit/80d18dd93d6fca93ed82e21b5c253a98687d16c7))
* **template:** floor a multi-line advisory on the installed line ([#1648](https://github.com/evanharmon1/harmon-init/issues/1648)) ([6a640ea](https://github.com/evanharmon1/harmon-init/commit/6a640eabed3b9b7559958723d7302c72bcfdb2c9))
* **template:** stop selector lower bounds from raising security-audit-fix floors ([#1644](https://github.com/evanharmon1/harmon-init/issues/1644)) ([7eb0c21](https://github.com/evanharmon1/harmon-init/commit/7eb0c21067090f63afc8604c8779061eb4894db0))
* **template:** sync harmon-devkit skills to v0.57.0 ([#1649](https://github.com/evanharmon1/harmon-init/issues/1649)) ([bd698a7](https://github.com/evanharmon1/harmon-init/commit/bd698a7210019f014b8fec9ecc70a454d7cb2e68))

## [5.7.0](https://github.com/evanharmon1/harmon-init/compare/v5.6.0...v5.7.0) (2026-10-12)


### Features

* **devflow:** let .devflow.toml choose when the integration stage requests PR review ([#1641](https://github.com/evanharmon1/harmon-init/issues/1641)) ([1529af2](https://github.com/evanharmon1/harmon-init/commit/1529af2ef3b8bb2957ca454fac0502cebaee1bff))
* **template:** open a scheduled remediation PR when the dependency audit finds high advisories ([#1632](https://github.com/evanharmon1/harmon-init/issues/1632)) ([413fd7b](https://github.com/evanharmon1/harmon-init/commit/413fd7bef606b4e604d0a75cbc90ad80978371e5))


### Bug Fixes

* **dev-flow:** accept the split disposition in the repo's adjudication schema and validator ([#1627](https://github.com/evanharmon1/harmon-init/issues/1627)) ([93a8ee0](https://github.com/evanharmon1/harmon-init/commit/93a8ee03693627a6f7377901ec12bb42866df33b))
* **dev-loop:** tighten the update-branch catch-up wording ([#1642](https://github.com/evanharmon1/harmon-init/issues/1642)) ([67aa007](https://github.com/evanharmon1/harmon-init/commit/67aa007d81feb8236944e6cc96babc21aa68369d))
* **docs:** say to re-lock after a floor-block update and narrow the upstream-audit claim ([#1637](https://github.com/evanharmon1/harmon-init/issues/1637)) ([8e790b3](https://github.com/evanharmon1/harmon-init/commit/8e790b3fa02f966c75a5cb130860b9f2a0aa37d2))
* **docs:** state that the herdr launch grant matches only a bare agent start command ([#1623](https://github.com/evanharmon1/harmon-init/issues/1623)) ([dd31c1d](https://github.com/evanharmon1/harmon-init/commit/dd31c1d436c427caed8ec245d2a6cf3d62c78796))
* **template:** refuse unreadable caps and publish only the audited commit in security-audit-fix ([#1638](https://github.com/evanharmon1/harmon-init/issues/1638)) ([0bce672](https://github.com/evanharmon1/harmon-init/commit/0bce6722a123ce04b66ba4aab5a1edfc9f707b37))
* **template:** sync harmon-devkit skills to v0.56.0 ([#1625](https://github.com/evanharmon1/harmon-init/issues/1625)) ([d2fd4d5](https://github.com/evanharmon1/harmon-init/commit/d2fd4d5fc56efd8901d978abe48ee90555ecdc05))

## [5.6.0](https://github.com/evanharmon1/harmon-init/compare/v5.5.1...v5.6.0) (2026-10-11)


### Features

* **dev-loop:** catch a PR up to its base with GitHub update-branch ([#1626](https://github.com/evanharmon1/harmon-init/issues/1626)) ([ac070e2](https://github.com/evanharmon1/harmon-init/commit/ac070e2cee0af95a7940999dd226892def439a94))
* **labels:** provision implementer model labels and organization issue fields from the registry ([#1613](https://github.com/evanharmon1/harmon-init/issues/1613)) ([37e590b](https://github.com/evanharmon1/harmon-init/commit/37e590b9e5697cfaea81b8b5df474a23992a056b))


### Bug Fixes

* **agents:** name the split disposition in the round-2 checkpoint ([#1615](https://github.com/evanharmon1/harmon-init/issues/1615)) ([28ded9f](https://github.com/evanharmon1/harmon-init/commit/28ded9f556ff449d48c9cd1c3c9e098cd6d7213e))
* **codex:** move GPT model pins to the 6.1 Sol and 6 Astra and Luna lines ([#1622](https://github.com/evanharmon1/harmon-init/issues/1622)) ([a4c1697](https://github.com/evanharmon1/harmon-init/commit/a4c16972c9d45fbdfbf5959d0a00a32d1f742c35))
* **decisions:** move the GET-only wrapper decision into its own ADR ([#1620](https://github.com/evanharmon1/harmon-init/issues/1620)) ([0d9fea3](https://github.com/evanharmon1/harmon-init/commit/0d9fea35367a638b3e44b593d7a7c23bd4dc04a0))
* **devflow:** reject an empty merge-base policy path ([#1629](https://github.com/evanharmon1/harmon-init/issues/1629)) ([f93e0c2](https://github.com/evanharmon1/harmon-init/commit/f93e0c2614f9e59c5031d5ac0f3c05bb989d5ca4))
* **devflow:** treat an absent policy and absent registry as a determinate built-in fallback ([#1619](https://github.com/evanharmon1/harmon-init/issues/1619)) ([bf2f31b](https://github.com/evanharmon1/harmon-init/commit/bf2f31bdc4eef3a3f2abb62b11f50723c2ac1530))
* **tests:** stop test-agent-profile inheriting the web session's agent marker ([#1631](https://github.com/evanharmon1/harmon-init/issues/1631)) ([fad24be](https://github.com/evanharmon1/harmon-init/commit/fad24befe5c71cdf60f3cb40ceee227e7d9b35c6))

## [5.5.1](https://github.com/evanharmon1/harmon-init/compare/v5.5.0...v5.5.1) (2026-10-10)


### Bug Fixes

* **ci:** report why Claude workflows fail and retry once with an alternate token ([#1585](https://github.com/evanharmon1/harmon-init/issues/1585)) ([bd5c09d](https://github.com/evanharmon1/harmon-init/commit/bd5c09d8bd66161f0affe563a2dd7567feb033ad))
* **devcontainer:** route agent-posture API reads through a GET-only wrapper ([#1594](https://github.com/evanharmon1/harmon-init/issues/1594)) ([42ee716](https://github.com/evanharmon1/harmon-init/commit/42ee71684d605a5a0dd4b2438a60c3b5ef5b681e))
* **devcontainer:** update shared image to 42ee7168 ([#1605](https://github.com/evanharmon1/harmon-init/issues/1605)) ([de9fdba](https://github.com/evanharmon1/harmon-init/commit/de9fdbab4221cf71ce52f1349b593bb0e7887941))
* **devflow:** add an absent merge-base policy flag and usage exits for bad tier options ([#1588](https://github.com/evanharmon1/harmon-init/issues/1588)) ([3fd05eb](https://github.com/evanharmon1/harmon-init/commit/3fd05eb6a2740c818e2c5a56bd46491505e889b6))
* **docs:** record that the agent posture does not block force pushes outside main ([#1607](https://github.com/evanharmon1/harmon-init/issues/1607)) ([f327702](https://github.com/evanharmon1/harmon-init/commit/f327702760ff4dc9ef12f77aa1378392d6961ed8))
* **hooks:** lint only the git commit segment's own message ([#1583](https://github.com/evanharmon1/harmon-init/issues/1583)) ([89f6a26](https://github.com/evanharmon1/harmon-init/commit/89f6a26310ccee47c9e2e54777ab117a481726ba))
* **labels:** let triage remove human when the work no longer qualifies ([#1587](https://github.com/evanharmon1/harmon-init/issues/1587)) ([eaed739](https://github.com/evanharmon1/harmon-init/commit/eaed7396b4f9d9d654bab3aed0b3f718ec535328))
* **registry:** record verified reasoning-effort support per harness ([#1610](https://github.com/evanharmon1/harmon-init/issues/1610)) ([9c9c887](https://github.com/evanharmon1/harmon-init/commit/9c9c8879bdeee22f6b23ca3635b9f3616b2253af))
* **remote-env:** verify sibling identity, fetch only remote-tracking refs, and report degraded preparation ([#1593](https://github.com/evanharmon1/harmon-init/issues/1593)) ([a1527a6](https://github.com/evanharmon1/harmon-init/commit/a1527a682972a5183fdaab8e070143d8ed571a45))
* **taskfile:** resolve validate:links against ROOT_DIR and forbid PWD in Taskfiles ([#1600](https://github.com/evanharmon1/harmon-init/issues/1600)) ([e8624e3](https://github.com/evanharmon1/harmon-init/commit/e8624e34371e0196c8b374cca08b207bee7c3318))
* **template:** check provider locks correctly from linked-worktree hooks ([#1606](https://github.com/evanharmon1/harmon-init/issues/1606)) ([5133557](https://github.com/evanharmon1/harmon-init/commit/5133557a0bf50769df454cb142d206142771d122))
* **template:** ship template-owned pnpm security floors and audit the web-astro fixture ([#1604](https://github.com/evanharmon1/harmon-init/issues/1604)) ([97084c9](https://github.com/evanharmon1/harmon-init/commit/97084c9a21cf47ade4292c1b1fd0da3653039cdb))
* **template:** sync harmon-devkit skills to v0.54.0 ([#1609](https://github.com/evanharmon1/harmon-init/issues/1609)) ([0c43fa1](https://github.com/evanharmon1/harmon-init/commit/0c43fa1220f3d2eee1c5129e5164db06e9fafb1d))

## [5.5.0](https://github.com/evanharmon1/harmon-init/compare/v5.4.0...v5.5.0) (2026-10-09)


### Features

* **agent-registry:** record model lines with versions and per-harness effort levels ([#1579](https://github.com/evanharmon1/harmon-init/issues/1579)) ([d361a51](https://github.com/evanharmon1/harmon-init/commit/d361a514acef49b59887f8030c4662ec89e393cf))


### Bug Fixes

* **template:** sync harmon-devkit skills to v0.53.0 ([#1580](https://github.com/evanharmon1/harmon-init/issues/1580)) ([37d64aa](https://github.com/evanharmon1/harmon-init/commit/37d64aa0f60f19883a109a7c4ccd9f45c7d0d86c))

## [5.4.0](https://github.com/evanharmon1/harmon-init/compare/v5.3.0...v5.4.0) (2026-10-09)


### Features

* **dev-loop:** apply the convergence rules to the integration stage ([#1563](https://github.com/evanharmon1/harmon-init/issues/1563)) ([30909ed](https://github.com/evanharmon1/harmon-init/commit/30909edf63b5d4853a82050cf76a37ea4b10ae92))
* **remote-env:** prepare web checkouts from a SessionStart hook and fetch existing siblings ([#1575](https://github.com/evanharmon1/harmon-init/issues/1575)) ([62e28af](https://github.com/evanharmon1/harmon-init/commit/62e28afd4ffb12f0df2b0d20a9dd8c013cd9a202))


### Bug Fixes

* **devcontainer:** state the web write boundary one way and date the gh pr merge claims ([#1565](https://github.com/evanharmon1/harmon-init/issues/1565)) ([ec0fa2d](https://github.com/evanharmon1/harmon-init/commit/ec0fa2d9a5e3ae0591bb29ee0e1a8ce758d442bb))
* **devflow:** refuse a dangling policy symlink and keep tier evidence honest ([#1566](https://github.com/evanharmon1/harmon-init/issues/1566)) ([6b1be25](https://github.com/evanharmon1/harmon-init/commit/6b1be256448ff3ad2bd6aaf918ea0d4d49008c0e))
* **devflow:** refuse a policy path through a dangling directory symlink ([#1573](https://github.com/evanharmon1/harmon-init/issues/1573)) ([dd28801](https://github.com/evanharmon1/harmon-init/commit/dd28801038c66b855284a975ebbbd4a9f2f16c00))
* **docs:** name the review-trigger approval hook beside the merge guard ([#1574](https://github.com/evanharmon1/harmon-init/issues/1574)) ([d9415db](https://github.com/evanharmon1/harmon-init/commit/d9415db1a99d9a7bb1d26c3521acd6e50a87011b))
* **docs:** say issue-field events carry an actor, and why Foreman still arms only from labels ([#1567](https://github.com/evanharmon1/harmon-init/issues/1567)) ([11ee0b3](https://github.com/evanharmon1/harmon-init/commit/11ee0b32c1e3ca2a231458d2d75f1a0ceb16d282))
* **labels:** drop the retired suggest namespace from the agent registry ([#1562](https://github.com/evanharmon1/harmon-init/issues/1562)) ([3b83d2d](https://github.com/evanharmon1/harmon-init/commit/3b83d2dc55911622329c2f85fc13e21c40f8bfa3))
* **settings:** approve exact review-trigger commands through a hook ([#1568](https://github.com/evanharmon1/harmon-init/issues/1568)) ([f9f4b1b](https://github.com/evanharmon1/harmon-init/commit/f9f4b1bd99922c5a6973cc88f31fc809694208f7))
* **tests:** make test-setup-remote immune to SIGPIPE and symlinked temp dirs ([#1569](https://github.com/evanharmon1/harmon-init/issues/1569)) ([e2ee1de](https://github.com/evanharmon1/harmon-init/commit/e2ee1de318ebca2515ef789f8f006c900ed5afbf))

## [5.3.0](https://github.com/evanharmon1/harmon-init/compare/v5.2.1...v5.3.0) (2026-10-08)


### Features

* **devcontainer:** drop the merge guards from the bot and agent postures ([#1551](https://github.com/evanharmon1/harmon-init/issues/1551)) ([1b4d9f7](https://github.com/evanharmon1/harmon-init/commit/1b4d9f74c7b3ef30a63ad6cdd2eddd2e82e49260))


### Bug Fixes

* **claude:** re-sync git-merge-guard with the host's wrapper-position invariant ([#1559](https://github.com/evanharmon1/harmon-init/issues/1559)) ([4f66d24](https://github.com/evanharmon1/harmon-init/commit/4f66d248d0a4d6abfb97b91d81e64d7a8dcf3307))
* **devcontainer:** record the Claude Code on the web walkthrough and the PAT-only identity route ([#1544](https://github.com/evanharmon1/harmon-init/issues/1544)) ([b3c2321](https://github.com/evanharmon1/harmon-init/commit/b3c232141b3e736062022ce2f7aff6774d9bf2a9))
* **devcontainer:** settle the Claude Code on the web walkthrough follow-ups ([#1555](https://github.com/evanharmon1/harmon-init/issues/1555)) ([c5f8384](https://github.com/evanharmon1/harmon-init/commit/c5f8384760dfeba5bb5c90da466a73559dfd0f76))
* **devcontainer:** update shared image to 50e46da4 ([#1543](https://github.com/evanharmon1/harmon-init/issues/1543)) ([0f0e654](https://github.com/evanharmon1/harmon-init/commit/0f0e654ff1853a3a022484375a41f5249fa82b92))
* **docs:** generate the classification rubric short form from label-registry.json ([#1545](https://github.com/evanharmon1/harmon-init/issues/1545)) ([9d987ad](https://github.com/evanharmon1/harmon-init/commit/9d987ad7ce71cd92c524e6a0bda3fcd6c929c4d8))
* **template:** sync harmon-devkit skills to v0.52.0 ([#1554](https://github.com/evanharmon1/harmon-init/issues/1554)) ([7fbc3a2](https://github.com/evanharmon1/harmon-init/commit/7fbc3a20df08799fd7790186f7e9c8b6d6178774))
* **tests:** isolate the status and devkit-sync tests from the ambient environment ([#1556](https://github.com/evanharmon1/harmon-init/issues/1556)) ([0edd24b](https://github.com/evanharmon1/harmon-init/commit/0edd24bab14b4c021b51872b5887d925477a80ca))
* **tests:** make the retired-field guards able to fail again ([#1553](https://github.com/evanharmon1/harmon-init/issues/1553)) ([6ed0df2](https://github.com/evanharmon1/harmon-init/commit/6ed0df2dfcdd3427e385d07b2b8873ff37c37263))

## [5.2.1](https://github.com/evanharmon1/harmon-init/compare/v5.2.0...v5.2.1) (2026-10-07)


### Bug Fixes

* **ci:** harden three classification reconciler edge cases ([#1540](https://github.com/evanharmon1/harmon-init/issues/1540)) ([a971fd1](https://github.com/evanharmon1/harmon-init/commit/a971fd1202752a95e349e8563ac55eba898a9342))
* **claude:** sync git-merge-guard with the parser-based host copy ([#1542](https://github.com/evanharmon1/harmon-init/issues/1542)) ([b9670cc](https://github.com/evanharmon1/harmon-init/commit/b9670ccf8086f1423491bfa4e6812b8b0589eb36))
* **devcontainer:** make the bootstrap's uv and npm installers trust the system CA store ([#1539](https://github.com/evanharmon1/harmon-init/issues/1539)) ([50e46da](https://github.com/evanharmon1/harmon-init/commit/50e46da45934baed7277fab15129327be45e879f))

## [5.2.0](https://github.com/evanharmon1/harmon-init/compare/v5.1.0...v5.2.0) (2026-10-06)


### Features

* **docs:** document the classification axes, the triaged predicate and the agent queue ([#1525](https://github.com/evanharmon1/harmon-init/issues/1525)) ([e3df5ee](https://github.com/evanharmon1/harmon-init/commit/e3df5eec8d548ad01a4e38e0e6868c98f532d38f))

## [5.1.0](https://github.com/evanharmon1/harmon-init/compare/v5.0.1...v5.1.0) (2026-10-05)


### Features

* **labels:** make human the top-level label for issues a human primarily completes ([#1518](https://github.com/evanharmon1/harmon-init/issues/1518)) ([d7dbfa5](https://github.com/evanharmon1/harmon-init/commit/d7dbfa59ac8841d04bb3bcd3ba0611201f654eee))


### Bug Fixes

* **devcontainer:** update shared image to 38ee5b13 ([#1519](https://github.com/evanharmon1/harmon-init/issues/1519)) ([2c035ac](https://github.com/evanharmon1/harmon-init/commit/2c035ac23f08e62ea1ef3e6772c32e2c4aafc1a4))

## [5.0.1](https://github.com/evanharmon1/harmon-init/compare/v5.0.0...v5.0.1) (2026-10-04)


### Bug Fixes

* **ci:** keep node reachable for an npm lefthook in the setup-remote test ([#1514](https://github.com/evanharmon1/harmon-init/issues/1514)) ([d7c779f](https://github.com/evanharmon1/harmon-init/commit/d7c779fff1e785af57b2de327c8af6e61d895aa9))
* **pm:** stop provisioning the Priority and Size project fields and respecify the views ([#1507](https://github.com/evanharmon1/harmon-init/issues/1507)) ([ba4c3e3](https://github.com/evanharmon1/harmon-init/commit/ba4c3e38516d078d2c53de64fb5fe148d04220f5))
* **template:** sync harmon-devkit skills to v0.51.0 ([#1515](https://github.com/evanharmon1/harmon-init/issues/1515)) ([a584606](https://github.com/evanharmon1/harmon-init/commit/a584606606a412a4f587882426e657f9b01d095f))

## [5.0.0](https://github.com/evanharmon1/harmon-init/compare/v4.49.0...v5.0.0) (2026-10-04)


### ⚠ BREAKING CHANGES

* **ci:** classification-reconcile.yml no longer declares the workflow_call inputs `use-token` and `repositories` or the `CLASSIFICATION_TOKEN` secret. An organization-wide walk is the standalone organization workflow in docs/architecture/ci-cd.md.

### Bug Fixes

* **ci:** let the classification reconciler run from an organization workflow that lacks the script ([#1505](https://github.com/evanharmon1/harmon-init/issues/1505)) ([216dbf9](https://github.com/evanharmon1/harmon-init/commit/216dbf9cc85c65c868c366313dff199f4c6cdbf4))

## [4.49.0](https://github.com/evanharmon1/harmon-init/compare/v4.48.0...v4.49.0) (2026-10-03)


### Features

* **ci:** ship the classification reconciler as a reusable workflow with a human-edit trigger ([#1495](https://github.com/evanharmon1/harmon-init/issues/1495)) ([40e612b](https://github.com/evanharmon1/harmon-init/commit/40e612ba9fa9660678303f93ce19a35a16eadee5))


### Bug Fixes

* **codex:** narrow the remote Codex policy guard's false positives and close its coverage gaps ([#1492](https://github.com/evanharmon1/harmon-init/issues/1492)) ([eaeab33](https://github.com/evanharmon1/harmon-init/commit/eaeab334ae93850a19d5206e9ef417885f3d2ff4))

## [4.48.0](https://github.com/evanharmon1/harmon-init/compare/v4.47.1...v4.48.0) (2026-10-03)


### Features

* add epic and umbrella labels ([#1397](https://github.com/evanharmon1/harmon-init/issues/1397)) ([421e493](https://github.com/evanharmon1/harmon-init/commit/421e493982eed76fa55cc5be93e84146c36c3d70))
* **agent-registry:** add trusted-orchestrator allowlist question and schema support ([#1374](https://github.com/evanharmon1/harmon-init/issues/1374)) ([#1401](https://github.com/evanharmon1/harmon-init/issues/1401)) ([cc6a216](https://github.com/evanharmon1/harmon-init/commit/cc6a21600f703f4d28c148768d22cfc38acbc01b))
* **agents:** allow agents to invoke /claim without confirmation ([#1420](https://github.com/evanharmon1/harmon-init/issues/1420)) ([b91df8b](https://github.com/evanharmon1/harmon-init/commit/b91df8bb9ac7b21168cf2beea70034a80bfa01aa))
* **claude:** replace the git merge ask rules with a branch-aware merge guard ([#1455](https://github.com/evanharmon1/harmon-init/issues/1455)) ([c8903a0](https://github.com/evanharmon1/harmon-init/commit/c8903a00a667c76097de170bab1a740aff67cd7b))
* **decisions:** record the issue-classification model and the derived tier in an ADR ([#1465](https://github.com/evanharmon1/harmon-init/issues/1465)) ([81073d4](https://github.com/evanharmon1/harmon-init/commit/81073d485cfa365a3b501e41f23e60e13f32a6e6))
* **devcontainer:** add an agent posture and devcontainer, stricter than bot ([#1436](https://github.com/evanharmon1/harmon-init/issues/1436)) ([2838c6b](https://github.com/evanharmon1/harmon-init/commit/2838c6bfbc0f8c763b43faae2a3d7a80fb56d4ec))
* **devcontainer:** bootstrap stock Ubuntu VMs from the shared image's pinned installs ([#1426](https://github.com/evanharmon1/harmon-init/issues/1426)) ([28839b8](https://github.com/evanharmon1/harmon-init/commit/28839b8bda69c8eba194fd358c917b5c076586bf))
* **devflow:** 6x wall-clock limits and refresh agent registry ([#1428](https://github.com/evanharmon1/harmon-init/issues/1428)) ([dff0f0f](https://github.com/evanharmon1/harmon-init/commit/dff0f0f961d6ddfbc31198df772f7a7be3a9ca5c))
* **devflow:** derive the issue tier from risk and complexity in the policy reader ([#1475](https://github.com/evanharmon1/harmon-init/issues/1475)) ([81bbe78](https://github.com/evanharmon1/harmon-init/commit/81bbe78784c0b146e754e80030274ff95e10cf51))
* **labels:** add the classification label families and retire suggest:* and tier:adaptive ([#1477](https://github.com/evanharmon1/harmon-init/issues/1477)) ([6e46a7c](https://github.com/evanharmon1/harmon-init/commit/6e46a7c7783cafa69863f128dfcee0f6557a0a83))
* **pm:** add (HUMAN)/(QA) human-task collector issues ([#1421](https://github.com/evanharmon1/harmon-init/issues/1421)) ([16a4905](https://github.com/evanharmon1/harmon-init/commit/16a49051ebb48d71bce3162698dd48272defaf1c))
* **pm:** add the Priority (AI) axis — p0–p4 suggested by agents, overridden by the human Priority ([#1480](https://github.com/evanharmon1/harmon-init/issues/1480)) ([8de097a](https://github.com/evanharmon1/harmon-init/commit/8de097af38043d06858c709f9db0caf1e3220db6))
* **pm:** provision the classification issue fields on organizations and rewrite the Effort ladder ([#1482](https://github.com/evanharmon1/harmon-init/issues/1482)) ([8a1e6e4](https://github.com/evanharmon1/harmon-init/commit/8a1e6e4da64ed44cd6b86c82f98d53acd8316562))
* **remote-env:** add Fly.io Sprites as an opt-in platform for remote lanes ([#1476](https://github.com/evanharmon1/harmon-init/issues/1476)) ([818fc8c](https://github.com/evanharmon1/harmon-init/commit/818fc8c0bd466cd0e80184e6abe64b88df410ac9))
* **remote-env:** deliver the agent posture through the shared bootstrap ([#1440](https://github.com/evanharmon1/harmon-init/issues/1440)) ([9dd7aea](https://github.com/evanharmon1/harmon-init/commit/9dd7aeab8f34ee56b15ef5ea7333c003122f0c65))
* **remote-env:** prepare a remote checkout for the dev loop with task setup:remote ([#1443](https://github.com/evanharmon1/harmon-init/issues/1443)) ([b4a660c](https://github.com/evanharmon1/harmon-init/commit/b4a660c337a9078381ce54718f61aba13f5e6352))
* **remote-env:** state the remote Codex second-model rule and guard clouds against its credentials ([#1459](https://github.com/evanharmon1/harmon-init/issues/1459)) ([b3e100c](https://github.com/evanharmon1/harmon-init/commit/b3e100ca1a1c27365220d7eee3cb4241544a7f01))


### Bug Fixes

* **ci:** run verify's test targets in the Build workflow through one aggregate task ([#1483](https://github.com/evanharmon1/harmon-init/issues/1483)) ([1cc3726](https://github.com/evanharmon1/harmon-init/commit/1cc37264608e0d7900aa20eb78149f94f86a28b3))
* **decisions:** rename ADRs 0002–0009 to date names and repair the index ([#1458](https://github.com/evanharmon1/harmon-init/issues/1458)) ([a551aeb](https://github.com/evanharmon1/harmon-init/commit/a551aeb0617eca84eb29180e571e14dcdf47ec1c))
* **devcontainer:** clone related repos without a gh login and after one ([#1439](https://github.com/evanharmon1/harmon-init/issues/1439)) ([3524d02](https://github.com/evanharmon1/harmon-init/commit/3524d02b110feeeb7c7b4b0dd60ce00fe5b5c150))
* **devcontainer:** guard the scope-refresh bootstrap detach and pass it the checkout parent ([#1474](https://github.com/evanharmon1/harmon-init/issues/1474)) ([de3be7b](https://github.com/evanharmon1/harmon-init/commit/de3be7b649220d7b601de1e5e0ba46aedd636e7e))
* **devcontainer:** narrow the helper-URL arm, keep IPv6 scp hosts, and never pick an ancestor store ([#1481](https://github.com/evanharmon1/harmon-init/issues/1481)) ([baf251a](https://github.com/evanharmon1/harmon-init/commit/baf251a0a258ede30dc0f061d90f7401c166fa71))
* **devcontainer:** update shared image to 9dd7aeab ([#1396](https://github.com/evanharmon1/harmon-init/issues/1396)) ([421f1b2](https://github.com/evanharmon1/harmon-init/commit/421f1b2821b3819da66d8e6b0d72c98895fe7955))
* **scripts:** make the gh-backed session scripts work behind a REST-only GitHub proxy ([#1430](https://github.com/evanharmon1/harmon-init/issues/1430)) ([51e8a78](https://github.com/evanharmon1/harmon-init/commit/51e8a78aada38158792be0c5f2b2b02d6c6938d5))
* **status:** read the latest release over REST and report it unavailable when the read fails ([#1468](https://github.com/evanharmon1/harmon-init/issues/1468)) ([a10e2b8](https://github.com/evanharmon1/harmon-init/commit/a10e2b8d48516586f6a3e8349c2be290fbd056fc))
* **template:** move Renovate weekly update schedule to Saturday with Sunday buffer ([#1423](https://github.com/evanharmon1/harmon-init/issues/1423)) ([c9a65af](https://github.com/evanharmon1/harmon-init/commit/c9a65af5580d7c60acf89e9f60f3cdc73eed53c8))
* **template:** sync harmon-devkit skills to v0.49.0 ([#1422](https://github.com/evanharmon1/harmon-init/issues/1422)) ([f9c261e](https://github.com/evanharmon1/harmon-init/commit/f9c261ef1a7c08a129bba25b992ec3f2fa7c7e18))

## [4.47.1](https://github.com/evanharmon1/harmon-init/compare/v4.47.0...v4.47.1) (2026-09-24)


### Bug Fixes

* **devcontainer:** resolve repo root without git in assert and smoke scripts ([#1382](https://github.com/evanharmon1/harmon-init/issues/1382)) ([b6178f4](https://github.com/evanharmon1/harmon-init/commit/b6178f47477fb231b42c5cc22f15604d25df7408))

## [4.47.0](https://github.com/evanharmon1/harmon-init/compare/v4.46.0...v4.47.0) (2026-09-24)


### Features

* **template:** gate formatter upgrades on unchanged rendered output ([#1366](https://github.com/evanharmon1/harmon-init/issues/1366)) ([3ade29e](https://github.com/evanharmon1/harmon-init/commit/3ade29e4dd712c049c836efde24adb7d761a6b4e))


### Bug Fixes

* **ci:** keep pnpm stores job-private ([#1365](https://github.com/evanharmon1/harmon-init/issues/1365)) ([66e8ea3](https://github.com/evanharmon1/harmon-init/commit/66e8ea3312515f60ad635c4a714ea75d3b1f4d35))
* **devflow:** say carry needs only the vendored assets, now that v0.47.0 ships them ([#1381](https://github.com/evanharmon1/harmon-init/issues/1381)) ([bcb7f32](https://github.com/evanharmon1/harmon-init/commit/bcb7f32ed378b4b9e84c456647545499f8c62370))
* retire OpenSpec from harmon-init ([#1364](https://github.com/evanharmon1/harmon-init/issues/1364)) ([44b14eb](https://github.com/evanharmon1/harmon-init/commit/44b14ebd4bbbf55f0ae82bb7eba14180a51fc0e0))
* **scripts:** decouple heredocs from if conditions for cross-version shfmt compatibility ([#1380](https://github.com/evanharmon1/harmon-init/issues/1380)) ([45dab06](https://github.com/evanharmon1/harmon-init/commit/45dab06e3d8f40c332f54a4b734cda66167184fb))
* **template:** sync harmon-devkit skills to v0.47.0 ([#1379](https://github.com/evanharmon1/harmon-init/issues/1379)) ([95f2ea6](https://github.com/evanharmon1/harmon-init/commit/95f2ea6c2810e6da48c9a5d540d00feed5739c71))
* **test:** make the setup-action tool tests hermetic to tools already on PATH ([#1378](https://github.com/evanharmon1/harmon-init/issues/1378)) ([44d1e6d](https://github.com/evanharmon1/harmon-init/commit/44d1e6d9311774f1f297d72e95d0322107ab65ac))

## [4.46.0](https://github.com/evanharmon1/harmon-init/compare/v4.45.0...v4.46.0) (2026-09-24)


### Features

* **devcontainer:** fail fast when oh-my-pi's hashes are stale ([#1362](https://github.com/evanharmon1/harmon-init/issues/1362)) ([becee72](https://github.com/evanharmon1/harmon-init/commit/becee720195bee48097732a9e157ad0c281f0435))
* **devflow:** document the carry-forward carve-out for a provably unchanged change ([#1344](https://github.com/evanharmon1/harmon-init/issues/1344)) ([61a5d73](https://github.com/evanharmon1/harmon-init/commit/61a5d73b6a6494aff5dc8e781d65f13928daff8b))
* **devflow:** exempt base-merge-only review cycles from the integration cap ([#1340](https://github.com/evanharmon1/harmon-init/issues/1340)) ([b858d59](https://github.com/evanharmon1/harmon-init/commit/b858d595259d4198a89caa5db6dcc17ccff24b31)), closes [#1326](https://github.com/evanharmon1/harmon-init/issues/1326)
* **template:** add use_gemini_code_assist option for gemini code assist reviews ([#1301](https://github.com/evanharmon1/harmon-init/issues/1301)) ([5300cf7](https://github.com/evanharmon1/harmon-init/commit/5300cf7bab610bac7f0d0b885a7f0399e7d82fb7))


### Bug Fixes

* **ci:** stop PR body edits re-running the build matrix, and pre-flight the closing-keyword guard ([#1335](https://github.com/evanharmon1/harmon-init/issues/1335)) ([0444a91](https://github.com/evanharmon1/harmon-init/commit/0444a91c9a16e694111709797984510ad762408c))
* **ci:** update shellcheck version pins to v0.11.0 ([#1303](https://github.com/evanharmon1/harmon-init/issues/1303)) ([ff79e60](https://github.com/evanharmon1/harmon-init/commit/ff79e60924e3a53544d0d45362f6e25813194585))
* **devcontainer:** assert the bot profile gh login is the bot ([#1311](https://github.com/evanharmon1/harmon-init/issues/1311)) ([a353fb5](https://github.com/evanharmon1/harmon-init/commit/a353fb563a2a88d99efcdf3e728d76600d4273d0))
* **devcontainer:** fail the build when a required tailnet cannot be joined ([#1318](https://github.com/evanharmon1/harmon-init/issues/1318)) ([79df34f](https://github.com/evanharmon1/harmon-init/commit/79df34fd991663869c82b29bb0d8bb3b657e33db))
* **devcontainer:** keep Codex model and reasoning effort overridable ([#1310](https://github.com/evanharmon1/harmon-init/issues/1310)) ([68579c7](https://github.com/evanharmon1/harmon-init/commit/68579c7bd71e05d55853c971f7229dd852745551))
* **devcontainer:** update shared image to 68579c7b ([#1316](https://github.com/evanharmon1/harmon-init/issues/1316)) ([e0461a7](https://github.com/evanharmon1/harmon-init/commit/e0461a756f2a72f81d4d8fc58ffe0b8de6f4a47a))
* **template:** allow `herdr agent start` in project-scope permissions ([#1306](https://github.com/evanharmon1/harmon-init/issues/1306)) ([ab364ba](https://github.com/evanharmon1/harmon-init/commit/ab364baae3074a9dcbeb088e3ef87b821e38306f))
* **template:** harden the rendered devcontainer, setup-action, and session-audit defects from the v4.43.3 rollout ([#1319](https://github.com/evanharmon1/harmon-init/issues/1319)) ([5ab38d2](https://github.com/evanharmon1/harmon-init/commit/5ab38d2e6a994d5dfe60c527424a76aa48959a19))
* **template:** isolate npm major updates ([#1363](https://github.com/evanharmon1/harmon-init/issues/1363)) ([c7865ce](https://github.com/evanharmon1/harmon-init/commit/c7865ce0abacb2e612cfe6c85404d91af2dba924))
* **template:** keep lint-tool checksum pins in sync with Renovate version bumps ([#1352](https://github.com/evanharmon1/harmon-init/issues/1352)) ([ab44628](https://github.com/evanharmon1/harmon-init/commit/ab44628d9b9f743e069c56f24185c4221859df7d))
* **template:** make managed-hook extraction and permission checks portable to BSD sed/stat ([#1355](https://github.com/evanharmon1/harmon-init/issues/1355)) ([aa1df65](https://github.com/evanharmon1/harmon-init/commit/aa1df65db01a626c0b2b755883577b5c7be3a643))
* **template:** relax the protect-files Claude hook to credential-shaped paths only ([#1313](https://github.com/evanharmon1/harmon-init/issues/1313)) ([48295b2](https://github.com/evanharmon1/harmon-init/commit/48295b2122128a4fc0046bd9a8bc308f2ef193a7)), closes [#1308](https://github.com/evanharmon1/harmon-init/issues/1308)
* **template:** retire shepherd paths and vocabulary, fix the trigger-id, remediation-counter, and model-invocation wording ([#1304](https://github.com/evanharmon1/harmon-init/issues/1304)) ([5a5c350](https://github.com/evanharmon1/harmon-init/commit/5a5c3504542bca730b11bb46d811520019a8df47))
* **template:** stop double-pinning wrangler in Cloudflare workflows ([#1357](https://github.com/evanharmon1/harmon-init/issues/1357)) ([6558400](https://github.com/evanharmon1/harmon-init/commit/6558400a66455d78b16a2f554a957e50748e01b4))
* **template:** sync harmon-devkit skills to v0.46.0 ([#1300](https://github.com/evanharmon1/harmon-init/issues/1300)) ([3479572](https://github.com/evanharmon1/harmon-init/commit/3479572a01939939512aba30b5f5a4c28cb17f39))

## [4.45.0](https://github.com/evanharmon1/harmon-init/compare/v4.44.0...v4.45.0) (2026-09-18)


### Features

* **docs:** use index.md for folder landing pages instead of README.md ([#1296](https://github.com/evanharmon1/harmon-init/issues/1296)) ([a520b7e](https://github.com/evanharmon1/harmon-init/commit/a520b7eeff7d39b9d4c513c43e76a334fc76e9f2))

## [4.44.0](https://github.com/evanharmon1/harmon-init/compare/v4.43.3...v4.44.0) (2026-09-18)


### Features

* **devcontainer:** install Fresh editor and rename reset alias to pnpm-relock ([#1293](https://github.com/evanharmon1/harmon-init/issues/1293)) ([636fd70](https://github.com/evanharmon1/harmon-init/commit/636fd70610653eca951fa4665280d312effc3a28))
* **devcontainer:** install nano and ttt editor ([#1295](https://github.com/evanharmon1/harmon-init/issues/1295)) ([a578c84](https://github.com/evanharmon1/harmon-init/commit/a578c844a4036f3473df9089d5368de2ac9ace28))


### Bug Fixes

* **devcontainer:** update shared image to a578c844 ([#1294](https://github.com/evanharmon1/harmon-init/issues/1294)) ([811202d](https://github.com/evanharmon1/harmon-init/commit/811202d490b8e218eab709fa335b01140761f000))
* **template:** sync harmon-devkit skills to v0.45.0 ([#1252](https://github.com/evanharmon1/harmon-init/issues/1252)) ([9e928a4](https://github.com/evanharmon1/harmon-init/commit/9e928a400047e40fd7c9c487bfeca3385dc8710c))

## [4.43.3](https://github.com/evanharmon1/harmon-init/compare/v4.43.2...v4.43.3) (2026-09-13)


### Bug Fixes

* **decisions:** accept ADR 0008/0009 and mark 0007's amendment in effect ([#1230](https://github.com/evanharmon1/harmon-init/issues/1230)) ([04ad4e4](https://github.com/evanharmon1/harmon-init/commit/04ad4e443533f19e6616a6fa687af58dca381c52))
* **devcontainer:** update shared image to 1be1d57d ([#1234](https://github.com/evanharmon1/harmon-init/issues/1234)) ([038aaed](https://github.com/evanharmon1/harmon-init/commit/038aaed47403601ee5318cb10b858f2e362d9f4d))
* **template:** sync harmon-devkit skills to v0.44.0 ([#1231](https://github.com/evanharmon1/harmon-init/issues/1231)) ([306d3c4](https://github.com/evanharmon1/harmon-init/commit/306d3c432b96e00bedcaf286dca195197194c8a6))

## [4.43.2](https://github.com/evanharmon1/harmon-init/compare/v4.43.1...v4.43.2) (2026-09-12)


### Bug Fixes

* **ci:** enforce pinned lint tool versions ([#1218](https://github.com/evanharmon1/harmon-init/issues/1218)) ([780d869](https://github.com/evanharmon1/harmon-init/commit/780d86903b29f878e46b6198185b5e2d8d1f233c))
* **ci:** reclaim disk before devcontainer assertion ([#1216](https://github.com/evanharmon1/harmon-init/issues/1216)) ([d119b0b](https://github.com/evanharmon1/harmon-init/commit/d119b0b0869c713d3c0c39c9f40977a503d6355c))
* **devcontainer:** harden Antigravity ownership and recovery ([#1219](https://github.com/evanharmon1/harmon-init/issues/1219)) ([a5352c9](https://github.com/evanharmon1/harmon-init/commit/a5352c9247db0279b779e630b821d3475b7bb528))
* harden shell pipeline status handling ([#1222](https://github.com/evanharmon1/harmon-init/issues/1222)) ([5e6a2e8](https://github.com/evanharmon1/harmon-init/commit/5e6a2e81bf1e0fa1dca7631db7ae2768dff7b37e))
* **template:** sync harmon-devkit skills to v0.41.1 ([#1215](https://github.com/evanharmon1/harmon-init/issues/1215)) ([8131a24](https://github.com/evanharmon1/harmon-init/commit/8131a243f3395eecbb02e12dd1043a24da94be53))

## [4.43.1](https://github.com/evanharmon1/harmon-init/compare/v4.43.0...v4.43.1) (2026-09-09)


### Bug Fixes

* **ci:** make fixture teardown resilient ([#1211](https://github.com/evanharmon1/harmon-init/issues/1211)) ([c1ea519](https://github.com/evanharmon1/harmon-init/commit/c1ea5191eabc968433fcd401621808a49ec1b1b0))
* **ci:** mirror offline result-schemas and claim-release-merged tests in build workflow ([#1195](https://github.com/evanharmon1/harmon-init/issues/1195)) ([dcc5bc1](https://github.com/evanharmon1/harmon-init/commit/dcc5bc1373bf3b6bbfaf254435919e1d867af871))
* preserve bind-mounted devcontainer Git ownership ([#1214](https://github.com/evanharmon1/harmon-init/issues/1214)) ([f03466f](https://github.com/evanharmon1/harmon-init/commit/f03466f4b8c7c4433782ecf93f3a7a607c1645e2))
* **template:** sync harmon-devkit skills to v0.40.0 ([#1191](https://github.com/evanharmon1/harmon-init/issues/1191)) ([c67ed8f](https://github.com/evanharmon1/harmon-init/commit/c67ed8f0f603ac6060930ecd36e939a77314e842))
* **worktree:** isolate truncation shim probes ([#1212](https://github.com/evanharmon1/harmon-init/issues/1212)) ([89e12e6](https://github.com/evanharmon1/harmon-init/commit/89e12e6f1a98889e2a63b66982889d11dd8ab3b0))

## [4.43.0](https://github.com/evanharmon1/harmon-init/compare/v4.42.2...v4.43.0) (2026-09-07)


### Features

* adopt Dev Flow v2 policy contract ([#1159](https://github.com/evanharmon1/harmon-init/issues/1159)) ([eb199d0](https://github.com/evanharmon1/harmon-init/commit/eb199d03d917e77c4533a052107809b861a7ee48))
* **ci:** document dual-layer CI_RUNS_ON variable hierarchy and precedence ([#1158](https://github.com/evanharmon1/harmon-init/issues/1158)) ([3f639a5](https://github.com/evanharmon1/harmon-init/commit/3f639a5632b7ce67aa23eca819a4c8ef22a31f88))
* **ci:** promote the bot container assertion to a required context ([#1177](https://github.com/evanharmon1/harmon-init/issues/1177)) ([1a8df67](https://github.com/evanharmon1/harmon-init/commit/1a8df679cdacfd5f7c20418c924927e090a94367))
* **ci:** skip redundant tool downloads on pre-baked runner images ([#1140](https://github.com/evanharmon1/harmon-init/issues/1140)) ([897fdda](https://github.com/evanharmon1/harmon-init/commit/897fddae9ff704bbcf41e8fd276d4072dff38f6c))
* **devcontainer:** bot autonomy modules for Copilot CLI, pi, and oh-my-pi ([#1165](https://github.com/evanharmon1/harmon-init/issues/1165)) ([6d2befb](https://github.com/evanharmon1/harmon-init/commit/6d2befb534dcfaf4588306d29e6d45e4324ba97f))
* **devcontainer:** fail-closed bot autonomy bootstrap for every installed harness ([#1150](https://github.com/evanharmon1/harmon-init/issues/1150)) ([c720eab](https://github.com/evanharmon1/harmon-init/commit/c720eab0e64dfabb1591622017f6631d05df42b9))
* **image:** add Copilot CLI, pi, oh-my-pi; remove Gemini CLI; bump herdr to 0.8.2 ([#1149](https://github.com/evanharmon1/harmon-init/issues/1149)) ([3069d85](https://github.com/evanharmon1/harmon-init/commit/3069d85f214a0e9f676ccab17d186768669bcf9a))
* **template:** add task audit:ruleset to detect live-vs-file ruleset drift ([#1185](https://github.com/evanharmon1/harmon-init/issues/1185)) ([50de2a4](https://github.com/evanharmon1/harmon-init/commit/50de2a401edf2fa95ef977d60b182c5969c57a4f))


### Bug Fixes

* **devcontainer:** reconcile a dangling agy link on the antigravity early return ([#1178](https://github.com/evanharmon1/harmon-init/issues/1178)) ([4bdc9c8](https://github.com/evanharmon1/harmon-init/commit/4bdc9c8ca92e3babfdf32ccf636ac26810496f5c))
* **devcontainer:** update shared image to 3069d85f ([#1152](https://github.com/evanharmon1/harmon-init/issues/1152)) ([7def6e5](https://github.com/evanharmon1/harmon-init/commit/7def6e5c86ac16d7f3d84c08ba5ce69ad472212c))
* **openspec:** archive the bot-autonomy and harness-matrix changes and retarget references ([#1166](https://github.com/evanharmon1/harmon-init/issues/1166)) ([a442158](https://github.com/evanharmon1/harmon-init/commit/a44215821f9130cf981c4a2be30796127aea776e))
* **openspec:** reconcile the bot-autonomy steady-state spec with shipped behavior ([#1172](https://github.com/evanharmon1/harmon-init/issues/1172)) ([7d28387](https://github.com/evanharmon1/harmon-init/commit/7d28387ea97559cb7df4af325a4e53016f406634))
* remove the guard-process-kill hook ([#1145](https://github.com/evanharmon1/harmon-init/issues/1145)) ([1670e39](https://github.com/evanharmon1/harmon-init/commit/1670e39ea2bd86db058507c0151f4880e94a3d9b))
* **template:** record the unattributed-changes approval flag in the checked-in ruleset ([#1182](https://github.com/evanharmon1/harmon-init/issues/1182)) ([416c7b5](https://github.com/evanharmon1/harmon-init/commit/416c7b58384d145a957974783afe7198561271b6))
* **template:** shrink the AGENTS.md Dev Loop to policy and a pointer ([#1167](https://github.com/evanharmon1/harmon-init/issues/1167)) ([34b658c](https://github.com/evanharmon1/harmon-init/commit/34b658cb577fc9c1961624f49b4952dcd41b7042)), closes [#1082](https://github.com/evanharmon1/harmon-init/issues/1082)
* **template:** sync harmon-devkit skills to v0.39.0 ([#1144](https://github.com/evanharmon1/harmon-init/issues/1144)) ([6eb5e5a](https://github.com/evanharmon1/harmon-init/commit/6eb5e5ae6b50026ef181ed312d63927f958ba9ad))

## [4.42.2](https://github.com/evanharmon1/harmon-init/compare/v4.42.1...v4.42.2) (2026-09-01)


### Bug Fixes

* document Coder bot access and Herdr ([#1138](https://github.com/evanharmon1/harmon-init/issues/1138)) ([92fd541](https://github.com/evanharmon1/harmon-init/commit/92fd5414f24e6451da55f60a26df5b6187a7c609))

## [4.42.1](https://github.com/evanharmon1/harmon-init/compare/v4.42.0...v4.42.1) (2026-08-31)


### Bug Fixes

* **devcontainer:** update shared image to 8100424e ([#1132](https://github.com/evanharmon1/harmon-init/issues/1132)) ([e9c73ed](https://github.com/evanharmon1/harmon-init/commit/e9c73ed6cbc35291e6d24e5be8c02d6f2d807589))
* **template:** sync harmon-devkit skills to v0.38.0 ([#1133](https://github.com/evanharmon1/harmon-init/issues/1133)) ([d18947b](https://github.com/evanharmon1/harmon-init/commit/d18947b4ff20cb325bd69218f66d5ce80d7ea19e))

## [4.42.0](https://github.com/evanharmon1/harmon-init/compare/v4.41.0...v4.42.0) (2026-08-31)


### Features

* reconcile CI runner routing safely ([#1121](https://github.com/evanharmon1/harmon-init/issues/1121)) ([295ce07](https://github.com/evanharmon1/harmon-init/commit/295ce07d31d23e4d2e556d33b1ad6b9867d01f44))
* **template:** name decision records by date instead of sequence number ([#1119](https://github.com/evanharmon1/harmon-init/issues/1119)) ([65a002d](https://github.com/evanharmon1/harmon-init/commit/65a002dff93490f05ab8bf9d423e12461abe9249))


### Bug Fixes

* **hooks:** ask only on commands that can terminate a process ([#1122](https://github.com/evanharmon1/harmon-init/issues/1122)) ([73657b5](https://github.com/evanharmon1/harmon-init/commit/73657b58732c9a020de6f6a15cc2a2fa50ed9655))
* widen Claude Code Bash allowlist for read-only commands ([#1129](https://github.com/evanharmon1/harmon-init/issues/1129)) ([4000447](https://github.com/evanharmon1/harmon-init/commit/400044776890b9ab63517875ef071c5130c6cfe2))

## [4.41.0](https://github.com/evanharmon1/harmon-init/compare/v4.40.0...v4.41.0) (2026-08-29)


### Features

* add guarded unregistered-label retirement ([#1079](https://github.com/evanharmon1/harmon-init/issues/1079)) ([c0fdab6](https://github.com/evanharmon1/harmon-init/commit/c0fdab624e6b8b2021497344f1257e5fa2201432))
* **ci:** gate issue closure on completed criteria ([#1099](https://github.com/evanharmon1/harmon-init/issues/1099)) ([50415d9](https://github.com/evanharmon1/harmon-init/commit/50415d9596dd75e9f1264e723ab57211937e6c83))
* **dev-loop:** drop task ci from pre-PR path, keep on demand ([#1107](https://github.com/evanharmon1/harmon-init/issues/1107)) ([c8e3627](https://github.com/evanharmon1/harmon-init/commit/c8e3627310bba0f975a1f1d612f0c573eeefebaf))
* **devcontainer:** add shared Terraform tooling ([#1059](https://github.com/evanharmon1/harmon-init/issues/1059)) ([79ad7fb](https://github.com/evanharmon1/harmon-init/commit/79ad7fb3879d7eeb086b7fdac1350be0b7d91773))
* **devflow:** add schema v1 conformance contract ([#1067](https://github.com/evanharmon1/harmon-init/issues/1067)) ([8146b16](https://github.com/evanharmon1/harmon-init/commit/8146b16bd7384ca1ba880dbe05bb9b4870d71124))
* **hooks:** ask before terminating processes ([#1106](https://github.com/evanharmon1/harmon-init/issues/1106)) ([29cf81c](https://github.com/evanharmon1/harmon-init/commit/29cf81ce3debe8d7bf1b4efb1d1c9b38626a82b0))
* report skills vendoring status ([#1070](https://github.com/evanharmon1/harmon-init/issues/1070)) ([0cbfa0a](https://github.com/evanharmon1/harmon-init/commit/0cbfa0ab0182730e4bc17d997b45565a8168d662))


### Bug Fixes

* **agents:** anchor agy-adapter's CLAUDE_PROJECT_DIR to the worktree root ([#1096](https://github.com/evanharmon1/harmon-init/issues/1096)) ([5ca28aa](https://github.com/evanharmon1/harmon-init/commit/5ca28aad2c4351871816d6364f086092a4c0c2b4))
* **agents:** resolve agy-adapter path relative to .agents working directory ([#1108](https://github.com/evanharmon1/harmon-init/issues/1108)) ([9bad6da](https://github.com/evanharmon1/harmon-init/commit/9bad6da6cad818eb1616c9fce96454d1812edc09))
* **devcontainer:** make Claude PR status reliable ([#1068](https://github.com/evanharmon1/harmon-init/issues/1068)) ([39c6ed5](https://github.com/evanharmon1/harmon-init/commit/39c6ed5809a8cabab2a9f3b3e1851890a1c1d87d))
* **devcontainer:** update shared image to 79ad7fb3 ([#1065](https://github.com/evanharmon1/harmon-init/issues/1065)) ([521f1de](https://github.com/evanharmon1/harmon-init/commit/521f1de73323e3fe35749e001382e804c636bd68))
* release claims after partial-issue PRs merge ([#1098](https://github.com/evanharmon1/harmon-init/issues/1098)) ([84f3bf4](https://github.com/evanharmon1/harmon-init/commit/84f3bf45f7c1bdfdeb145ac928e8578c1beeb2ef))
* **template:** sync harmon-devkit skills to v0.37.0 ([#1111](https://github.com/evanharmon1/harmon-init/issues/1111)) ([f026040](https://github.com/evanharmon1/harmon-init/commit/f026040dd17084375991b59a783f6749d208e148))

## [4.40.0](https://github.com/evanharmon1/harmon-init/compare/v4.39.1...v4.40.0) (2026-08-25)


### Features

* **devflow:** rigor and strategy as the primary execution-policy axes ([#1057](https://github.com/evanharmon1/harmon-init/issues/1057)) ([ca03a94](https://github.com/evanharmon1/harmon-init/commit/ca03a945ad3c9be7f56e21c491dde49d7c6e8faf))


### Bug Fixes

* **template:** allowlist BMad content-hash manifest ([#1056](https://github.com/evanharmon1/harmon-init/issues/1056)) ([4ba209b](https://github.com/evanharmon1/harmon-init/commit/4ba209bd8221b41fa6de0045871ae93813881473))
* **template:** exclude installer-owned agent trees from content lints ([#1053](https://github.com/evanharmon1/harmon-init/issues/1053)) ([f84c266](https://github.com/evanharmon1/harmon-init/commit/f84c266d17d053507c41f1b7083c31688129fb8e))
* **template:** sync harmon-devkit skills to v0.36.0 ([#1060](https://github.com/evanharmon1/harmon-init/issues/1060)) ([7207f48](https://github.com/evanharmon1/harmon-init/commit/7207f48e610eb1360921cee8466fb8422e527b80))

## [4.39.1](https://github.com/evanharmon1/harmon-init/compare/v4.39.0...v4.39.1) (2026-08-25)


### Bug Fixes

* **devcontainer:** update shared image to 8d4db884 ([#1051](https://github.com/evanharmon1/harmon-init/issues/1051)) ([182e0e0](https://github.com/evanharmon1/harmon-init/commit/182e0e0dd52ef119b1053c845a2570e93a5faac3))

## [4.39.0](https://github.com/evanharmon1/harmon-init/compare/v4.38.0...v4.39.0) (2026-08-24)


### Features

* **docs:** add worktrees and Herdr operating guides ([#1043](https://github.com/evanharmon1/harmon-init/issues/1043)) ([09b8d11](https://github.com/evanharmon1/harmon-init/commit/09b8d116d2479e23da44b8c9422b6bddd5398302))


### Bug Fixes

* **template:** sync harmon-devkit skills to v0.35.0 ([#1035](https://github.com/evanharmon1/harmon-init/issues/1035)) ([3199d4b](https://github.com/evanharmon1/harmon-init/commit/3199d4b76bc0d533cc99819a6de5f7032555688a))

## [4.38.0](https://github.com/evanharmon1/harmon-init/compare/v4.37.2...v4.38.0) (2026-08-22)


### Features

* **pm:** add layer:infra to the default label registry ([#1026](https://github.com/evanharmon1/harmon-init/issues/1026)) ([442841b](https://github.com/evanharmon1/harmon-init/commit/442841b24a7f7fee6376ad1b4d39a6dadb9bca13))

## [4.37.2](https://github.com/evanharmon1/harmon-init/compare/v4.37.1...v4.37.2) (2026-08-22)


### Bug Fixes

* **claude-workflows:** let claude-code-action fetch the PR branch on private repos ([#1023](https://github.com/evanharmon1/harmon-init/issues/1023)) ([9ef2d03](https://github.com/evanharmon1/harmon-init/commit/9ef2d03e7866e2bedb714220c4e59b8edc1edbdc))
* require a visible stage ledger for multi-stage Dev Loop work ([#1020](https://github.com/evanharmon1/harmon-init/issues/1020)) ([32e6d3f](https://github.com/evanharmon1/harmon-init/commit/32e6d3f372ccdeba9d0a69103a2d27d4eaae08b7))
* **template:** sync harmon-devkit skills to v0.34.3 ([#1018](https://github.com/evanharmon1/harmon-init/issues/1018)) ([2256973](https://github.com/evanharmon1/harmon-init/commit/22569737df646863739f517e80283628a9626046))

## [4.37.1](https://github.com/evanharmon1/harmon-init/compare/v4.37.0...v4.37.1) (2026-08-21)


### Bug Fixes

* dedupe hardcoded trusted-org list in session-start-context.sh.jinja ([#1012](https://github.com/evanharmon1/harmon-init/issues/1012)) ([15175d4](https://github.com/evanharmon1/harmon-init/commit/15175d4f56465f654aa267a5d89c75a0b09d0631))
* let tools co-own same-name skills via a linker ignore list ([#1014](https://github.com/evanharmon1/harmon-init/issues/1014)) ([7383179](https://github.com/evanharmon1/harmon-init/commit/7383179091ed107ae351d2e5a7a2685bd8db81c7))
* stop baking sibling org names into generated repos ([#1013](https://github.com/evanharmon1/harmon-init/issues/1013)) ([06e9684](https://github.com/evanharmon1/harmon-init/commit/06e96840d6240ebdcb62e4fb41930a84a371c099))

## [4.37.0](https://github.com/evanharmon1/harmon-init/compare/v4.36.0...v4.37.0) (2026-08-21)


### Features

* **antigravity:** set Gemini 3.7 Flash (High) as default model ([#1010](https://github.com/evanharmon1/harmon-init/issues/1010)) ([9299556](https://github.com/evanharmon1/harmon-init/commit/929955674199103eee7accb975d425ca73d5bbea))
* enable stacking Gemini footer with custom status line ([#1005](https://github.com/evanharmon1/harmon-init/issues/1005)) ([b16d92a](https://github.com/evanharmon1/harmon-init/commit/b16d92aac254d983b41158d02ece2205ea43eb92))


### Bug Fixes

* **template:** sync harmon-devkit skills to v0.34.2 ([#1009](https://github.com/evanharmon1/harmon-init/issues/1009)) ([260ab65](https://github.com/evanharmon1/harmon-init/commit/260ab655cf465673fff6852f3b9d87a27bc37f2e))

## [4.36.0](https://github.com/evanharmon1/harmon-init/compare/v4.35.1...v4.36.0) (2026-08-21)


### Features

* balance Antigravity (agy) dev autonomy, harden bot headless bypass ([#1003](https://github.com/evanharmon1/harmon-init/issues/1003)) ([d23cc7f](https://github.com/evanharmon1/harmon-init/commit/d23cc7f28721f11a1deca1ff947c3915939f1b15))

## [4.35.1](https://github.com/evanharmon1/harmon-init/compare/v4.35.0...v4.35.1) (2026-08-20)


### Bug Fixes

* **devcontainer:** update shared image to 3e264228 ([#972](https://github.com/evanharmon1/harmon-init/issues/972)) ([e675ab1](https://github.com/evanharmon1/harmon-init/commit/e675ab1f283590d7ed1dfc56137291351f734642))
* **template:** sync harmon-devkit skills to v0.34.1 ([#1001](https://github.com/evanharmon1/harmon-init/issues/1001)) ([edbddb6](https://github.com/evanharmon1/harmon-init/commit/edbddb602ba0877ff8b79a061009421d78d2cf73))

## [4.35.0](https://github.com/evanharmon1/harmon-init/compare/v4.34.0...v4.35.0) (2026-08-20)


### Features

* add captured Coder devcontainer README badge ([#976](https://github.com/evanharmon1/harmon-init/issues/976)) ([bdbe337](https://github.com/evanharmon1/harmon-init/commit/bdbe3375f63c23142c68db23196d9781e61f75d9))
* add guarded clean:worktree-records task for safe worktree admin-record pruning ([#950](https://github.com/evanharmon1/harmon-init/issues/950)) ([3a4b8a5](https://github.com/evanharmon1/harmon-init/commit/3a4b8a56c666b6c5a19e6845952656e714091e8c))
* add OpenCode to the shared devcontainer ([#975](https://github.com/evanharmon1/harmon-init/issues/975)) ([2c42be9](https://github.com/evanharmon1/harmon-init/commit/2c42be9d2755f663fa027d3d2d11ed2a16f712b6))
* add safe session-cleanup task surface (audit:session-artifacts, clean:branches) ([#946](https://github.com/evanharmon1/harmon-init/issues/946)) ([d6094ab](https://github.com/evanharmon1/harmon-init/commit/d6094abb59b47eb2a22e9a509b126b1c2538417a))
* allow additional Foreman trusted actors ([#931](https://github.com/evanharmon1/harmon-init/issues/931)) ([915ffb6](https://github.com/evanharmon1/harmon-init/commit/915ffb6048386c11a4e64917d50dfd58c4420ab3))
* **devcontainer:** configure antigravity statusline in devcontainer ([#993](https://github.com/evanharmon1/harmon-init/issues/993)) ([3e26422](https://github.com/evanharmon1/harmon-init/commit/3e264228cc139315e549fc7b19fe95ea8dbbc4d9))
* devflow tier/method tables, validation, and AGENTS resolution rules ([#855](https://github.com/evanharmon1/harmon-init/issues/855)) ([#925](https://github.com/evanharmon1/harmon-init/issues/925)) ([93fb305](https://github.com/evanharmon1/harmon-init/commit/93fb30579f562e4e0d8f4d2f56f6ef22c3509419))
* extend the Codex severity scale with a non-gating P3 ([#961](https://github.com/evanharmon1/harmon-init/issues/961)) ([9faafc5](https://github.com/evanharmon1/harmon-init/commit/9faafc547173543ca55e6b216a5f5f7155643ffc)), closes [#923](https://github.com/evanharmon1/harmon-init/issues/923)
* make action task output colorful and explicit ([#971](https://github.com/evanharmon1/harmon-init/issues/971)) ([600ddc8](https://github.com/evanharmon1/harmon-init/commit/600ddc8a2c4cfe74df33d55a5e984de4690b6bb9))


### Bug Fixes

* close the known verify/CI target-list gaps in both layers ([#981](https://github.com/evanharmon1/harmon-init/issues/981)) ([5ccd73d](https://github.com/evanharmon1/harmon-init/commit/5ccd73d75161dc3786540fa53fd4beaa0c8e3ec1)), closes [#962](https://github.com/evanharmon1/harmon-init/issues/962) [#978](https://github.com/evanharmon1/harmon-init/issues/978)
* cover area: values in the per-repo label customization guidance ([#959](https://github.com/evanharmon1/harmon-init/issues/959)) ([2f01da1](https://github.com/evanharmon1/harmon-init/commit/2f01da15922458d382acce7509c368da9bad7543)), closes [#943](https://github.com/evanharmon1/harmon-init/issues/943)
* disambiguate generic area label buckets ([#984](https://github.com/evanharmon1/harmon-init/issues/984)) ([5d6252d](https://github.com/evanharmon1/harmon-init/commit/5d6252dc39e798527a62055c2ba6e13fae8b1628))
* document area tier and method label families ([#979](https://github.com/evanharmon1/harmon-init/issues/979)) ([8445e3c](https://github.com/evanharmon1/harmon-init/commit/8445e3c9df6fbc83816e8641f8bd08050a4a9777))
* execute the rendered label-registry gate in the render matrix ([#967](https://github.com/evanharmon1/harmon-init/issues/967)) ([42d1699](https://github.com/evanharmon1/harmon-init/commit/42d16998a28912e73ac5784166fd6eb2d2f3274a)), closes [#883](https://github.com/evanharmon1/harmon-init/issues/883)
* harden worktree:new branch publication, freshness evidence, and rollback ([#932](https://github.com/evanharmon1/harmon-init/issues/932)) ([224ddcb](https://github.com/evanharmon1/harmon-init/commit/224ddcbffa506ed0864e1bfd245e82a4c584fd57))
* make test:worktree teardown failures loud and named ([#926](https://github.com/evanharmon1/harmon-init/issues/926)) ([8833e48](https://github.com/evanharmon1/harmon-init/commit/8833e484a476b9c3096a17503bec9c5e05f2adfb)), closes [#899](https://github.com/evanharmon1/harmon-init/issues/899)
* pin and preinstall copier, and fail loudly when it is missing ([#970](https://github.com/evanharmon1/harmon-init/issues/970)) ([a099d1c](https://github.com/evanharmon1/harmon-init/commit/a099d1c76cf0d15e8a68efe6ebd27f6dc7352922)), closes [#921](https://github.com/evanharmon1/harmon-init/issues/921)
* reconcile project management guidance ([#933](https://github.com/evanharmon1/harmon-init/issues/933)) ([f6ec0a6](https://github.com/evanharmon1/harmon-init/commit/f6ec0a6807040b82c6a4b0dc3d2c1b6da2540ccb))
* refuse worktree removal and stale-record pruning over a merge autostash ([#954](https://github.com/evanharmon1/harmon-init/issues/954)) ([9fd30c8](https://github.com/evanharmon1/harmon-init/commit/9fd30c8ee39bee1ebd9f26015dacb5784d3c8d2d))
* refuse worktree removal over a deleted in-cone sparse flagged file ([#949](https://github.com/evanharmon1/harmon-init/issues/949)) ([1830989](https://github.com/evanharmon1/harmon-init/commit/1830989f9ce345a0c4f8239fff13d8162fd7bf23)), closes [#919](https://github.com/evanharmon1/harmon-init/issues/919)
* replay captured output when a rendered-repo gate fails ([#987](https://github.com/evanharmon1/harmon-init/issues/987)) ([a5ed0bd](https://github.com/evanharmon1/harmon-init/commit/a5ed0bda9d1a3591e15b37e1250053bd45a4509a)), closes [#934](https://github.com/evanharmon1/harmon-init/issues/934)
* report only what clean:branches will act on, and flag stale inputs ([#991](https://github.com/evanharmon1/harmon-init/issues/991)) ([b63847f](https://github.com/evanharmon1/harmon-init/commit/b63847f9a69aef31e22e465ab568cfa7f675433f)), closes [#958](https://github.com/evanharmon1/harmon-init/issues/958)
* resolve worktree:rm's target from the registry instead of constructing it ([#988](https://github.com/evanharmon1/harmon-init/issues/988)) ([5156d12](https://github.com/evanharmon1/harmon-init/commit/5156d124ea430d364be919b69fdb335a65468999)), closes [#963](https://github.com/evanharmon1/harmon-init/issues/963)
* route gh authentication to the host browser ([#977](https://github.com/evanharmon1/harmon-init/issues/977)) ([36cb29b](https://github.com/evanharmon1/harmon-init/commit/36cb29b9328d2d020676552edf176a42059f954b))
* run test:gh-scopes in the required CI lint job ([#960](https://github.com/evanharmon1/harmon-init/issues/960)) ([6f6fb71](https://github.com/evanharmon1/harmon-init/commit/6f6fb71d01b599dcc92cd9ba0b9b36547eab309e)), closes [#909](https://github.com/evanharmon1/harmon-init/issues/909)
* select the worktree Node installer from the repo's declared package manager ([#938](https://github.com/evanharmon1/harmon-init/issues/938)) ([0e6c842](https://github.com/evanharmon1/harmon-init/commit/0e6c842f47b588a4a249afba33de5621621008ad))
* **template:** allow .agents/skills/ symlinks in the sync scope guard ([#997](https://github.com/evanharmon1/harmon-init/issues/997)) ([a31534f](https://github.com/evanharmon1/harmon-init/commit/a31534f5b553910eab7b1db61140a047204b52b5))
* validate worktree:new --branch early with git's own ref grammar ([#955](https://github.com/evanharmon1/harmon-init/issues/955)) ([933972e](https://github.com/evanharmon1/harmon-init/commit/933972eabae4772a28860670ba13551f74e826ca))

## [4.34.0](https://github.com/evanharmon1/harmon-init/compare/v4.33.0...v4.34.0) (2026-08-16)


### Features

* ADR 0006 (method/tier axes) and rename rigor tiers to levels ([#917](https://github.com/evanharmon1/harmon-init/issues/917)) ([d5db8da](https://github.com/evanharmon1/harmon-init/commit/d5db8dab4815a93bf67a99082b3f7eea101ce2df))


### Bug Fixes

* worktree:rm refuses edits hidden by skip-worktree / assume-unchanged ([#918](https://github.com/evanharmon1/harmon-init/issues/918)) ([02408b0](https://github.com/evanharmon1/harmon-init/commit/02408b0be884dd80f9f3da665c1c517b693551d1))

## [4.33.0](https://github.com/evanharmon1/harmon-init/compare/v4.32.0...v4.33.0) (2026-08-16)


### Features

* propagate the method and tier families into the template manifest ([#915](https://github.com/evanharmon1/harmon-init/issues/915)) ([eaca3a2](https://github.com/evanharmon1/harmon-init/commit/eaca3a20465c3ac32151cf63babb022f9c22a499)), closes [#913](https://github.com/evanharmon1/harmon-init/issues/913)
* push each adjudicated challenge/review round to the branch ([#907](https://github.com/evanharmon1/harmon-init/issues/907)) ([9cf00ef](https://github.com/evanharmon1/harmon-init/commit/9cf00ef98992f80c3ae4b1897871141d9e0c8d7e))


### Bug Fixes

* make test:worktree's EXIT-trap assertion portable to Bash 3.2 ([#901](https://github.com/evanharmon1/harmon-init/issues/901)) ([5427d36](https://github.com/evanharmon1/harmon-init/commit/5427d36c6df9873e020478ee6ada8d5e9c6bbb7a)), closes [#844](https://github.com/evanharmon1/harmon-init/issues/844)
* make worktree:new remote-aware for the default base and the requested branch ([#906](https://github.com/evanharmon1/harmon-init/issues/906)) ([56d70b0](https://github.com/evanharmon1/harmon-init/commit/56d70b03d773aaa8bddc8a099cc98758879c2e53))
* serialize worktree lifecycle operations with per-path locks ([#911](https://github.com/evanharmon1/harmon-init/issues/911)) ([b9cd23a](https://github.com/evanharmon1/harmon-init/commit/b9cd23ae21775b53c06fff4d9e98de78b7c350c1))
* stop lefthook post-checkout deadlocking test:worktree on a never-EOF stdin ([#904](https://github.com/evanharmon1/harmon-init/issues/904)) ([bac1f41](https://github.com/evanharmon1/harmon-init/commit/bac1f410536eb207e1864863053610af5657deeb))

## [4.32.0](https://github.com/evanharmon1/harmon-init/compare/v4.31.0...v4.32.0) (2026-08-16)


### Features

* route the challenge/review stage through the gauntlet skill ([#895](https://github.com/evanharmon1/harmon-init/issues/895)) ([1e7dceb](https://github.com/evanharmon1/harmon-init/commit/1e7dceb4f81ca9bc377e3ec09cf989a0b2a158a5))


### Bug Fixes

* **setup:** mark setup:gh-scopes interactive so its TTY guard can pass ([#896](https://github.com/evanharmon1/harmon-init/issues/896)) ([535ffe7](https://github.com/evanharmon1/harmon-init/commit/535ffe706ea4d6e663685b554bd4db94434073c7))

## [4.31.0](https://github.com/evanharmon1/harmon-init/compare/v4.30.3...v4.31.0) (2026-08-15)


### Features

* **devflow:** add min_rounds floor and restructure-to-invariants damper ([#877](https://github.com/evanharmon1/harmon-init/issues/877)) ([18df411](https://github.com/evanharmon1/harmon-init/commit/18df411c1e241fb4f2dc9c26614c87a4d84d7469))
* single-source the label taxonomy in a label-registry manifest ([#873](https://github.com/evanharmon1/harmon-init/issues/873)) ([a462f86](https://github.com/evanharmon1/harmon-init/commit/a462f86ac8871e67cd9cdf88610e009803fa4c14))
* **status:** check gh token scopes at session start and add setup:gh-scopes ([#885](https://github.com/evanharmon1/harmon-init/issues/885)) ([9ca121e](https://github.com/evanharmon1/harmon-init/commit/9ca121e0f6ac2cfadad78f545855477bfa572f24))


### Bug Fixes

* **foreman:** bump pinned foreman to 2.5.0 and reconcile the adapter registry ([#868](https://github.com/evanharmon1/harmon-init/issues/868)) ([bb7bea0](https://github.com/evanharmon1/harmon-init/commit/bb7bea0d5878fc2e794387367b3191fa1e5fbfbe))
* **template:** delete the Domain and Layer issue/project fields ([#879](https://github.com/evanharmon1/harmon-init/issues/879)) ([3d63d54](https://github.com/evanharmon1/harmon-init/commit/3d63d54a738814205db28b9bedc9e3a4db27714e))
* **template:** issue forms apply labels, drop title prefixes, wire task/research ([#871](https://github.com/evanharmon1/harmon-init/issues/871)) ([47ff9f1](https://github.com/evanharmon1/harmon-init/commit/47ff9f1b6d59f0a8f8caed044ac2609c5d0e807d))
* **template:** stop task status hanging on a terminal ([#886](https://github.com/evanharmon1/harmon-init/issues/886)) ([0ed8bf7](https://github.com/evanharmon1/harmon-init/commit/0ed8bf7601a075c5f6102b29b9242590915d58ef))
* **template:** sync harmon-devkit skills to v0.31.0 ([#878](https://github.com/evanharmon1/harmon-init/issues/878)) ([80eeaef](https://github.com/evanharmon1/harmon-init/commit/80eeaef44b378014117cda4602389bf9e48f8b97))
* update to harmon-devkit v0.32.0 ([#893](https://github.com/evanharmon1/harmon-init/issues/893)) ([e5a2676](https://github.com/evanharmon1/harmon-init/commit/e5a26763b0f5fc1f9274bb7207f4473a805eafa9))

## [4.30.3](https://github.com/evanharmon1/harmon-init/compare/v4.30.2...v4.30.3) (2026-08-13)


### Bug Fixes

* **template:** sync harmon-devkit skills to v0.30.1 ([#859](https://github.com/evanharmon1/harmon-init/issues/859)) ([92f84f8](https://github.com/evanharmon1/harmon-init/commit/92f84f8f88f1ff49574ca6713759a3fcd381d4b7))

## [4.30.2](https://github.com/evanharmon1/harmon-init/compare/v4.30.1...v4.30.2) (2026-08-13)


### Bug Fixes

* **devcontainer:** update shared image to 597f9ee2 ([#835](https://github.com/evanharmon1/harmon-init/issues/835)) ([12f4339](https://github.com/evanharmon1/harmon-init/commit/12f4339cf13e922d616eed51469f333e46e8e0fe))

## [4.30.1](https://github.com/evanharmon1/harmon-init/compare/v4.30.0...v4.30.1) (2026-08-13)


### Bug Fixes

* **template:** register the session-end transcript archive hook in the devcontainer ([#832](https://github.com/evanharmon1/harmon-init/issues/832)) ([597f9ee](https://github.com/evanharmon1/harmon-init/commit/597f9ee24732a9bb8d2b34bedd8541d0bc8ffe1f))

## [4.30.0](https://github.com/evanharmon1/harmon-init/compare/v4.29.0...v4.30.0) (2026-08-13)


### Features

* **devcontainer:** one-command client-side launcher for the Dev Containers attach path ([#825](https://github.com/evanharmon1/harmon-init/issues/825)) ([27c4f1c](https://github.com/evanharmon1/harmon-init/commit/27c4f1cc7aa0ba56a1001debc099b770cee88e5e))
* **devcontainer:** warn when the image-baked config drifts from the checkout ([#821](https://github.com/evanharmon1/harmon-init/issues/821)) ([3d3d1d8](https://github.com/evanharmon1/harmon-init/commit/3d3d1d85e1432d1ae45d09d7381534313ee8fab7))


### Bug Fixes

* **devcontainer:** update shared image to e46904b1 ([#830](https://github.com/evanharmon1/harmon-init/issues/830)) ([22e090e](https://github.com/evanharmon1/harmon-init/commit/22e090eaa1008834701dde388d21103846b13ab1))
* **template:** install an optional session-end transcript archive hook in the devcontainer ([#816](https://github.com/evanharmon1/harmon-init/issues/816)) ([e46904b](https://github.com/evanharmon1/harmon-init/commit/e46904b128015bc03bc1b804826ac042e748c70e))
* **template:** state the Auto-review knobs as settled fact across both template layers ([#831](https://github.com/evanharmon1/harmon-init/issues/831)) ([6a847e7](https://github.com/evanharmon1/harmon-init/commit/6a847e75beac9b0ee7f36d145855d15bcbff16b9))
* **template:** sync harmon-devkit skills to v0.30.0 ([#807](https://github.com/evanharmon1/harmon-init/issues/807)) ([55daea2](https://github.com/evanharmon1/harmon-init/commit/55daea2aaacf082d560570fae6f096b3d605979b))

## [4.29.0](https://github.com/evanharmon1/harmon-init/compare/v4.28.1...v4.29.0) (2026-08-12)


### Features

* **template:** resolve dev-loop round caps from .devflow.toml rigor tiers ([#808](https://github.com/evanharmon1/harmon-init/issues/808)) ([2f64511](https://github.com/evanharmon1/harmon-init/commit/2f64511af00909332613dc9fdc0527a1fd7b4418))


### Bug Fixes

* **devcontainer:** stop silent recreations from clobbering persisted state ([#815](https://github.com/evanharmon1/harmon-init/issues/815)) ([a92e894](https://github.com/evanharmon1/harmon-init/commit/a92e894ce506ce9e14e19259e8659dcafe4988d5))
* **template:** bound the worktree fixture so a hung hook cannot stall verify ([#803](https://github.com/evanharmon1/harmon-init/issues/803)) ([df34ed2](https://github.com/evanharmon1/harmon-init/commit/df34ed22ea71a732868fd9619ace8a6bf57a15f2))

## [4.28.1](https://github.com/evanharmon1/harmon-init/compare/v4.28.0...v4.28.1) (2026-08-12)


### Bug Fixes

* add osvVulnerabilityAlerts so transitive advisories reach Renovate without Dependabot ([#797](https://github.com/evanharmon1/harmon-init/issues/797)) ([a91c07a](https://github.com/evanharmon1/harmon-init/commit/a91c07af00cc1d2b500c0e8835ffd937127490db))
* **template:** document settle instead of the manual disposition workaround ([#799](https://github.com/evanharmon1/harmon-init/issues/799)) ([a50dcd9](https://github.com/evanharmon1/harmon-init/commit/a50dcd9cfa913de0c82ea3cee8faa58ce2e2854a))
* **template:** mask pnpm by what the sandbox holds, not by naming system dirs ([#798](https://github.com/evanharmon1/harmon-init/issues/798)) ([d08f981](https://github.com/evanharmon1/harmon-init/commit/d08f981d3f9230606b2a2b6b401fbff2c3b5281a))
* **template:** sync harmon-devkit skills to v0.29.0 ([#789](https://github.com/evanharmon1/harmon-init/issues/789)) ([6f60e5c](https://github.com/evanharmon1/harmon-init/commit/6f60e5c5030e54413b695edc83ae09d803f62c0a))

## [4.28.0](https://github.com/evanharmon1/harmon-init/compare/v4.27.1...v4.28.0) (2026-08-11)


### Features

* add task worktree:new/rm as the blessed worktree entrypoint ([#777](https://github.com/evanharmon1/harmon-init/issues/777)) ([a88636d](https://github.com/evanharmon1/harmon-init/commit/a88636dec032951a9f9493180a0b2241eaba9c97))

## [4.27.1](https://github.com/evanharmon1/harmon-init/compare/v4.27.0...v4.27.1) (2026-08-11)


### Bug Fixes

* **template:** sync harmon-devkit skills to v0.28.0 ([#782](https://github.com/evanharmon1/harmon-init/issues/782)) ([39ea505](https://github.com/evanharmon1/harmon-init/commit/39ea5058a039bd2a07f4879f1f1a8bfa95dc0e7b))

## [4.27.0](https://github.com/evanharmon1/harmon-init/compare/v4.26.0...v4.27.0) (2026-08-11)


### Features

* converge review loops on adjudicated severity; route Codex polling to vendored checker ([#766](https://github.com/evanharmon1/harmon-init/issues/766)) ([4804d14](https://github.com/evanharmon1/harmon-init/commit/4804d14f69c36e1847599d374306a16c2e27335f))
* **status:** surface local credential checks at session start ([#771](https://github.com/evanharmon1/harmon-init/issues/771)) ([922a3c6](https://github.com/evanharmon1/harmon-init/commit/922a3c6da0c21fcc39b95d3a091ae77b79142351))


### Bug Fixes

* gitignore .claude/worktrees so agent worktrees never break renders ([#769](https://github.com/evanharmon1/harmon-init/issues/769)) ([4ffc1ca](https://github.com/evanharmon1/harmon-init/commit/4ffc1ca8a25aff4ce4621f32c9a1c01d455cec68))
* isolate each template-test job in its own temp root ([#775](https://github.com/evanharmon1/harmon-init/issues/775)) ([c5cdfa2](https://github.com/evanharmon1/harmon-init/commit/c5cdfa213a713b56faf9d023d3de584dc9de0a1c)), closes [#476](https://github.com/evanharmon1/harmon-init/issues/476)
* **template:** sync harmon-devkit skills to v0.27.0 ([#773](https://github.com/evanharmon1/harmon-init/issues/773)) ([48b99ed](https://github.com/evanharmon1/harmon-init/commit/48b99edd02f23255a96c4155b8ce7f5f4617aa6d))

## [4.26.0](https://github.com/evanharmon1/harmon-init/compare/v4.25.3...v4.26.0) (2026-08-10)


### Features

* refresh agent registry for 2026 model lineups, gpt/mai renames, qwen wrappers, broker harnesses ([#758](https://github.com/evanharmon1/harmon-init/issues/758)) ([76fdbb8](https://github.com/evanharmon1/harmon-init/commit/76fdbb8c4fc7ae65547230c6a2d55bbc4e6719a6))
* **status:** assert local credential readiness in task status:setup ([#735](https://github.com/evanharmon1/harmon-init/issues/735)) ([ba0bee1](https://github.com/evanharmon1/harmon-init/commit/ba0bee1085708d5f9a4249f85b39de2f417b8ce0))


### Bug Fixes

* **template:** sync harmon-devkit skills to v0.26.0 ([#760](https://github.com/evanharmon1/harmon-init/issues/760)) ([fd3e1c6](https://github.com/evanharmon1/harmon-init/commit/fd3e1c68ae3f047453ff032dab9f03e8ad7c4b4b))

## [4.25.3](https://github.com/evanharmon1/harmon-init/compare/v4.25.2...v4.25.3) (2026-08-10)


### Bug Fixes

* keep shipped docs from reconstructing Claude trigger phrases, with a lint guard ([#744](https://github.com/evanharmon1/harmon-init/issues/744)) ([b30107a](https://github.com/evanharmon1/harmon-init/commit/b30107a2d843a09bd75aec52aec5231f3ca66d9a))

## [4.25.2](https://github.com/evanharmon1/harmon-init/compare/v4.25.1...v4.25.2) (2026-08-10)


### Bug Fixes

* **devcontainer:** update shared image to 72bafab6 ([#740](https://github.com/evanharmon1/harmon-init/issues/740)) ([a800292](https://github.com/evanharmon1/harmon-init/commit/a800292bfeb52b419a49dc9815ff6145a8bb0c1e))
* gate project-automation board writes on head repository and reviewDecision ([#741](https://github.com/evanharmon1/harmon-init/issues/741)) ([fc9af2e](https://github.com/evanharmon1/harmon-init/commit/fc9af2ec14091b0ffc7e7c5e071f193096643d05))
* **template:** sync harmon-devkit skills to v0.25.1 ([#730](https://github.com/evanharmon1/harmon-init/issues/730)) ([a9b0e14](https://github.com/evanharmon1/harmon-init/commit/a9b0e14c6a669ad4dc95d20fbd8f68ba851b67e8))

## [4.25.1](https://github.com/evanharmon1/harmon-init/compare/v4.25.0...v4.25.1) (2026-08-10)


### Bug Fixes

* **template:** sync harmon-devkit skills to v0.24.2 ([#728](https://github.com/evanharmon1/harmon-init/issues/728)) ([abb9c8c](https://github.com/evanharmon1/harmon-init/commit/abb9c8ce1cd85ff0b0266c9835ed0f81bf29f442))

## [4.25.0](https://github.com/evanharmon1/harmon-init/compare/v4.24.1...v4.25.0) (2026-08-10)


### Features

* make Claude workflows mention-only and claim-aware ([#718](https://github.com/evanharmon1/harmon-init/issues/718)) ([509358e](https://github.com/evanharmon1/harmon-init/commit/509358e15455eeb9774a1bb6f5db5dc2c81824fe))
* publish the complete label taxonomy and agent registry documentation ([#727](https://github.com/evanharmon1/harmon-init/issues/727)) ([b6b38d7](https://github.com/evanharmon1/harmon-init/commit/b6b38d73d1c1de9de7030d7b7680f4008dcd8285))


### Bug Fixes

* **template:** stop forcing CLAUDE_CODE_EFFORT_LEVEL=max in devcontainers ([#724](https://github.com/evanharmon1/harmon-init/issues/724)) ([ae12ab9](https://github.com/evanharmon1/harmon-init/commit/ae12ab95bdeec6d4e42786cbcc2093935b2e436e))

## [4.24.1](https://github.com/evanharmon1/harmon-init/compare/v4.24.0...v4.24.1) (2026-08-09)


### Bug Fixes

* **template:** sync harmon-devkit skills to v0.24.1 ([#715](https://github.com/evanharmon1/harmon-init/issues/715)) ([021f3a4](https://github.com/evanharmon1/harmon-init/commit/021f3a454911daaafe91ff68070bfc9aae62811a))

## [4.24.0](https://github.com/evanharmon1/harmon-init/compare/v4.23.1...v4.24.0) (2026-08-09)


### Features

* pair Claude and Codex configuration ([#708](https://github.com/evanharmon1/harmon-init/issues/708)) ([6c71438](https://github.com/evanharmon1/harmon-init/commit/6c71438a339fe842b97bcab95ac9addd04d3eef5))


### Bug Fixes

* **devcontainer:** update shared image to 6c71438a ([#711](https://github.com/evanharmon1/harmon-init/issues/711)) ([29d389e](https://github.com/evanharmon1/harmon-init/commit/29d389e40c2d57e13922dd77970292f59c1be471))
* **devcontainer:** update shared image to e09f420b ([#706](https://github.com/evanharmon1/harmon-init/issues/706)) ([9baf8e7](https://github.com/evanharmon1/harmon-init/commit/9baf8e7f461c77a14fa0b3edac5eaa973af09bc9))
* **template:** sync harmon-devkit skills to v0.24.0 ([#713](https://github.com/evanharmon1/harmon-init/issues/713)) ([d0bb9d1](https://github.com/evanharmon1/harmon-init/commit/d0bb9d172b2d1c4b32e82909639e19526dd2021b))

## [4.23.1](https://github.com/evanharmon1/harmon-init/compare/v4.23.0...v4.23.1) (2026-08-09)


### Bug Fixes

* complete the claim vocabulary transition and prepare the live agent label migration ([#699](https://github.com/evanharmon1/harmon-init/issues/699)) ([e5c9141](https://github.com/evanharmon1/harmon-init/commit/e5c91414b55a14b9847bb77fdd10a4510bd383ee))

## [4.23.0](https://github.com/evanharmon1/harmon-init/compare/v4.22.0...v4.23.0) (2026-08-09)


### Features

* **devcontainer:** configure autonomous Antigravity CLI ([#701](https://github.com/evanharmon1/harmon-init/issues/701)) ([e09f420](https://github.com/evanharmon1/harmon-init/commit/e09f420b36b8113bc3e3d7f5d567a0985c1d0bea))
* remove the Agent field and re-key agent-queue planning on suggest:* labels ([#697](https://github.com/evanharmon1/harmon-init/issues/697)) ([d0025c4](https://github.com/evanharmon1/harmon-init/commit/d0025c453e49a211dd4b99c4a3e29773c1be4f02))


### Bug Fixes

* **template:** sync harmon-devkit skills to v0.23.1 ([#704](https://github.com/evanharmon1/harmon-init/issues/704)) ([206db31](https://github.com/evanharmon1/harmon-init/commit/206db31d3ca6f0508f439a40cbe695ea46d34fb8))

## [4.22.0](https://github.com/evanharmon1/harmon-init/compare/v4.21.0...v4.22.0) (2026-08-09)


### Features

* adopt draft-first Foreman and the current-head reviewer gate ([#689](https://github.com/evanharmon1/harmon-init/issues/689)) ([54c4f39](https://github.com/evanharmon1/harmon-init/commit/54c4f3971be10aa6501fa906209c7c5913435fc3))

## [4.21.0](https://github.com/evanharmon1/harmon-init/compare/v4.20.0...v4.21.0) (2026-08-08)


### Features

* **agents:** port agy-adapter and claude hooks ([#682](https://github.com/evanharmon1/harmon-init/issues/682)) ([afaf092](https://github.com/evanharmon1/harmon-init/commit/afaf092a51d64066e194bd6201c3584a5ac36587))


### Bug Fixes

* **devcontainer:** update shared image to 2704ac66 ([#688](https://github.com/evanharmon1/harmon-init/issues/688)) ([2d2533e](https://github.com/evanharmon1/harmon-init/commit/2d2533eacc4d5e44627f5d671145afdf93a414e4))

## [4.20.0](https://github.com/evanharmon1/harmon-init/compare/v4.19.1...v4.20.0) (2026-08-08)


### Features

* drive label provisioning from the agent registry with a drift gate ([#676](https://github.com/evanharmon1/harmon-init/issues/676)) ([1ecfa3f](https://github.com/evanharmon1/harmon-init/commit/1ecfa3f2a347e0b593d8be19c2e0c3dfbe126d9f))


### Bug Fixes

* **devcontainer:** disable the Claude Code auto-updater in the shared image ([#684](https://github.com/evanharmon1/harmon-init/issues/684)) ([2704ac6](https://github.com/evanharmon1/harmon-init/commit/2704ac669ee918f07dda97cf7c3214c6f7c53482))
* **template:** sync harmon-devkit skills to v0.23.0 ([#675](https://github.com/evanharmon1/harmon-init/issues/675)) ([6563cd3](https://github.com/evanharmon1/harmon-init/commit/6563cd320b3076c1cc36aac2bd2e5ea336ec5810))

## [4.19.1](https://github.com/evanharmon1/harmon-init/compare/v4.19.0...v4.19.1) (2026-08-08)


### Bug Fixes

* make skills-sync PR lifecycle draft-first ([#672](https://github.com/evanharmon1/harmon-init/issues/672)) ([201ea5c](https://github.com/evanharmon1/harmon-init/commit/201ea5c7ae257df0e56ea4b09c50c5496228ddbc))

## [4.19.0](https://github.com/evanharmon1/harmon-init/compare/v4.18.0...v4.19.0) (2026-08-08)


### Features

* define the machine-readable agent registry ([#667](https://github.com/evanharmon1/harmon-init/issues/667)) ([cc5b735](https://github.com/evanharmon1/harmon-init/commit/cc5b735b6c512738cf8689df393df8a20d409cee))


### Bug Fixes

* conform agent registry validation ([#671](https://github.com/evanharmon1/harmon-init/issues/671)) ([7f52693](https://github.com/evanharmon1/harmon-init/commit/7f52693e81c405b2c6ea38f275ca0b4d491970c1))

## [4.18.0](https://github.com/evanharmon1/harmon-init/compare/v4.17.1...v4.18.0) (2026-08-07)


### Features

* **devcontainer:** add Herdr for persistent remote agent sessions in Coder workspaces ([#648](https://github.com/evanharmon1/harmon-init/issues/648)) ([dedd863](https://github.com/evanharmon1/harmon-init/commit/dedd863e6e06f98821db77f59e129c1da12ab42b))
* **devcontainer:** default to claude-opus-4-8 instead of claude-opus-5 ([#654](https://github.com/evanharmon1/harmon-init/issues/654)) ([a0d3ad0](https://github.com/evanharmon1/harmon-init/commit/a0d3ad0252d565a9a184122d7a006cbfe87ea1cd))
* **template:** ship scheduled skills-sync workflow to downstream repos ([#646](https://github.com/evanharmon1/harmon-init/issues/646)) ([e2db812](https://github.com/evanharmon1/harmon-init/commit/e2db812f3b30c16ef6ff20ed22ef9f14ffcbc125))


### Bug Fixes

* **devcontainer:** update shared image to dedd863e ([#651](https://github.com/evanharmon1/harmon-init/issues/651)) ([33740c1](https://github.com/evanharmon1/harmon-init/commit/33740c11f87dce25cdf118598d27709df3da4297))
* **template:** change snyk weekly cron to Sunday and add ponderous-docs to fleet ([#645](https://github.com/evanharmon1/harmon-init/issues/645)) ([fd5b2a6](https://github.com/evanharmon1/harmon-init/commit/fd5b2a64bd47477f27b08937e7331c409fb1d338))

## [4.17.1](https://github.com/evanharmon1/harmon-init/compare/v4.17.0...v4.17.1) (2026-08-07)


### Bug Fixes

* **devcontainer:** warn when an allow-listed secret is missing everywhere ([#640](https://github.com/evanharmon1/harmon-init/issues/640)) ([7837fbd](https://github.com/evanharmon1/harmon-init/commit/7837fbd63495d8a7a3884a4bc414ba49cb8bb07f)), closes [#639](https://github.com/evanharmon1/harmon-init/issues/639)
* **template:** sync harmon-devkit skills to v0.22.0 ([#641](https://github.com/evanharmon1/harmon-init/issues/641)) ([136c1a3](https://github.com/evanharmon1/harmon-init/commit/136c1a378d2248cbdbed156f9a0c17fc75e189bc))

## [4.17.0](https://github.com/evanharmon1/harmon-init/compare/v4.16.0...v4.17.0) (2026-08-06)


### Features

* **guard:** fail verify when a template file is gated on skill_categories ([#628](https://github.com/evanharmon1/harmon-init/issues/628)) ([5ff5172](https://github.com/evanharmon1/harmon-init/commit/5ff5172854cb948b22e523d7f4f85c95132ccdd6))


### Bug Fixes

* **template:** sync harmon-devkit skills to v0.21.1 ([#626](https://github.com/evanharmon1/harmon-init/issues/626)) ([f5dec8f](https://github.com/evanharmon1/harmon-init/commit/f5dec8f545384826acfd11475a043f29240c6507))

## [4.16.0](https://github.com/evanharmon1/harmon-init/compare/v4.15.2...v4.16.0) (2026-08-05)


### Features

* **template:** ship claim-release workflow so claims stop stranding ([#621](https://github.com/evanharmon1/harmon-init/issues/621)) ([570a1eb](https://github.com/evanharmon1/harmon-init/commit/570a1eb14f8701e14d68e59399c466c1b57d9741))

## [4.15.2](https://github.com/evanharmon1/harmon-init/compare/v4.15.1...v4.15.2) (2026-08-05)


### Bug Fixes

* **template:** sync harmon-devkit skills to v0.21.0 ([#618](https://github.com/evanharmon1/harmon-init/issues/618)) ([d755475](https://github.com/evanharmon1/harmon-init/commit/d7554754b636569acc08add1645b5e88cc590041))

## [4.15.1](https://github.com/evanharmon1/harmon-init/compare/v4.15.0...v4.15.1) (2026-08-05)


### Bug Fixes

* **codex-review:** bound over-long CLI stderr lines so the verdict stays readable ([#606](https://github.com/evanharmon1/harmon-init/issues/606)) ([ddd9bdf](https://github.com/evanharmon1/harmon-init/commit/ddd9bdf3deebad85c4b62b5b061daad23e1e1df0))
* **devcontainer:** own environment git config in the image's XDG layer ([#607](https://github.com/evanharmon1/harmon-init/issues/607)) ([f726535](https://github.com/evanharmon1/harmon-init/commit/f72653512d16a3c32fcf88263b1d579d3b2393ab)), closes [#542](https://github.com/evanharmon1/harmon-init/issues/542)
* keep the foreman probe tag out of git describe so dirty-tree verify passes ([#600](https://github.com/evanharmon1/harmon-init/issues/600)) ([4596f1a](https://github.com/evanharmon1/harmon-init/commit/4596f1a6cca018834287982112dbfc789ce92288))
* **template:** drop private-foreman caveats now that foreman is public ([#599](https://github.com/evanharmon1/harmon-init/issues/599)) ([07ce0b9](https://github.com/evanharmon1/harmon-init/commit/07ce0b97b8ece1729d32de60365654a250c42b54)), closes [#586](https://github.com/evanharmon1/harmon-init/issues/586)
* **template:** sync harmon-devkit skills to v0.20.3 ([#609](https://github.com/evanharmon1/harmon-init/issues/609)) ([09849c1](https://github.com/evanharmon1/harmon-init/commit/09849c1d87731aef934fa29aa91b62b99168b4da))

## [4.15.0](https://github.com/evanharmon1/harmon-init/compare/v4.14.4...v4.15.0) (2026-08-04)


### Features

* reduce foreman to a thin pinned-uvx integration (foreman v2) ([#584](https://github.com/evanharmon1/harmon-init/issues/584)) ([0a984de](https://github.com/evanharmon1/harmon-init/commit/0a984deabb73b5adac2e3a6ea82f6f95369599dd))


### Bug Fixes

* **template:** sync harmon-devkit skills to v0.20.2 ([#583](https://github.com/evanharmon1/harmon-init/issues/583)) ([0defa91](https://github.com/evanharmon1/harmon-init/commit/0defa91be21afe2a4d334ab483ad2f6916562b26))

## [4.14.4](https://github.com/evanharmon1/harmon-init/compare/v4.14.3...v4.14.4) (2026-08-04)


### Bug Fixes

* **template:** resolve Bunch and Obsidian paths against the calling user's home ([#578](https://github.com/evanharmon1/harmon-init/issues/578)) ([e18c7d5](https://github.com/evanharmon1/harmon-init/commit/e18c7d5fbb92dd5aaddb6bb64253859eaa3ebcfc))

## [4.14.3](https://github.com/evanharmon1/harmon-init/compare/v4.14.2...v4.14.3) (2026-08-03)


### Bug Fixes

* **devcontainer:** update shared image to 4fd95f15 ([#569](https://github.com/evanharmon1/harmon-init/issues/569)) ([fcd5a20](https://github.com/evanharmon1/harmon-init/commit/fcd5a207742e0f91151d1de9bc9015072d5bcf62))
* **template:** stop shipping references to the maintainer's personal dotfiles repo ([#573](https://github.com/evanharmon1/harmon-init/issues/573)) ([cd7f765](https://github.com/evanharmon1/harmon-init/commit/cd7f7659b178fb5a841508051aedd955cb04c930))

## [4.14.2](https://github.com/evanharmon1/harmon-init/compare/v4.14.1...v4.14.2) (2026-08-03)


### Bug Fixes

* **ci:** diff the release guard against the live base branch ([#570](https://github.com/evanharmon1/harmon-init/issues/570)) ([fdb4ad9](https://github.com/evanharmon1/harmon-init/commit/fdb4ad96ece3c675a59f21764f9f1b60fdcbe229))
* **devcontainer:** authenticate the dev profile as the operator, not the bot ([#559](https://github.com/evanharmon1/harmon-init/issues/559)) ([0704fbd](https://github.com/evanharmon1/harmon-init/commit/0704fbd6439951dc19e776269acf29d87e4f013b))
* **devcontainer:** document the ghostty terminfo entry and the SSH + docker exec gaps ([#554](https://github.com/evanharmon1/harmon-init/issues/554)) ([c490a39](https://github.com/evanharmon1/harmon-init/commit/c490a391b3be21a32f48e32c1ffce0aab4dbcb66))
* **devcontainer:** update shared image to c490a391 ([#562](https://github.com/evanharmon1/harmon-init/issues/562)) ([36ca786](https://github.com/evanharmon1/harmon-init/commit/36ca7866cdfbd606a4563fe7fa24b98734a463d2))
* **devcontainer:** update shared image to e0f52ee2 ([#568](https://github.com/evanharmon1/harmon-init/issues/568)) ([fe0bfd5](https://github.com/evanharmon1/harmon-init/commit/fe0bfd50aa1675d54abdad93e4d3dcda8d662a71))
* **template:** sync harmon-devkit skills to v0.19.0 ([#553](https://github.com/evanharmon1/harmon-init/issues/553)) ([8fc6778](https://github.com/evanharmon1/harmon-init/commit/8fc6778d0efbf68216e66da2eac7374fb1ea51e5))

## [4.14.1](https://github.com/evanharmon1/harmon-init/compare/v4.14.0...v4.14.1) (2026-08-03)


### Bug Fixes

* **devcontainer:** restore the Nerd Font glyphs in starship.toml ([#546](https://github.com/evanharmon1/harmon-init/issues/546)) ([f503fd1](https://github.com/evanharmon1/harmon-init/commit/f503fd1629b6f90825c3cff274b5d3b6bad9327d))

## [4.14.0](https://github.com/evanharmon1/harmon-init/compare/v4.13.0...v4.14.0) (2026-08-02)


### Features

* vendor harmon-devkit's shared subagents into .claude/agents ([#541](https://github.com/evanharmon1/harmon-init/issues/541)) ([9f1cb1e](https://github.com/evanharmon1/harmon-init/commit/9f1cb1e4ab3bb723852dcf5b0625fd72c2356a8c))


### Bug Fixes

* **devcontainer:** quiet the status line's two loudest glyphs ([#531](https://github.com/evanharmon1/harmon-init/issues/531)) ([3aec972](https://github.com/evanharmon1/harmon-init/commit/3aec97259015399c352d2a51a2cb92cafec1416c))
* **devcontainer:** render unknown context usage as n/a instead of 0% ([#529](https://github.com/evanharmon1/harmon-init/issues/529)) ([bbc92ef](https://github.com/evanharmon1/harmon-init/commit/bbc92efad68e35a112fb079105830155f2dbadc4))

## [4.13.0](https://github.com/evanharmon1/harmon-init/compare/v4.12.0...v4.13.0) (2026-08-02)


### Features

* cap the Codex review loops at 4 rounds each ([#533](https://github.com/evanharmon1/harmon-init/issues/533)) ([6043e1b](https://github.com/evanharmon1/harmon-init/commit/6043e1b6c7c5d0094f6f8e80414de19e6aed78de))


### Bug Fixes

* **template:** sync harmon-devkit skills to v0.16.0 ([#528](https://github.com/evanharmon1/harmon-init/issues/528)) ([f659853](https://github.com/evanharmon1/harmon-init/commit/f6598532484a043d59af7f66bf09a7da00ce85ce))

## [4.12.0](https://github.com/evanharmon1/harmon-init/compare/v4.11.2...v4.12.0) (2026-08-02)


### Features

* use draft PRs as the agent workbench ([#520](https://github.com/evanharmon1/harmon-init/issues/520)) ([bc99ffd](https://github.com/evanharmon1/harmon-init/commit/bc99ffd25c77ef82de36cc3894a3c2de2a03e3cc))

## [4.11.2](https://github.com/evanharmon1/harmon-init/compare/v4.11.1...v4.11.2) (2026-08-02)


### Bug Fixes

* **template:** sync harmon-devkit skills to v0.15.2 ([#524](https://github.com/evanharmon1/harmon-init/issues/524)) ([5c4d68d](https://github.com/evanharmon1/harmon-init/commit/5c4d68dec4b752aa0430492c0953ea1ce0332aea))

## [4.11.1](https://github.com/evanharmon1/harmon-init/compare/v4.11.0...v4.11.1) (2026-08-02)


### Bug Fixes

* **devcontainer:** update shared image to fc09257f ([#519](https://github.com/evanharmon1/harmon-init/issues/519)) ([0356ce1](https://github.com/evanharmon1/harmon-init/commit/0356ce179d970ab422fc04cac1371155a7ee085b))

## [4.11.0](https://github.com/evanharmon1/harmon-init/compare/v4.10.2...v4.11.0) (2026-08-01)


### Features

* **devcontainer:** convert consumers to the shared toolchain image ([#516](https://github.com/evanharmon1/harmon-init/issues/516)) ([80e5c1b](https://github.com/evanharmon1/harmon-init/commit/80e5c1b7b4232e2d364cae2c4fdd80a608c70c54))


### Bug Fixes

* **devcontainer:** avoid multi-arch public-pull digest collision ([#515](https://github.com/evanharmon1/harmon-init/issues/515)) ([da2da6f](https://github.com/evanharmon1/harmon-init/commit/da2da6f3d1dc14a97387fd6e75ed71d3ccf2cee6)), closes [#505](https://github.com/evanharmon1/harmon-init/issues/505)
* **devcontainer:** rewrite the Claude Code status line ([#513](https://github.com/evanharmon1/harmon-init/issues/513)) ([8c8800c](https://github.com/evanharmon1/harmon-init/commit/8c8800cbdb805a017a9370237a5cb80da395ba32))

## [4.10.2](https://github.com/evanharmon1/harmon-init/compare/v4.10.1...v4.10.2) (2026-08-01)


### Bug Fixes

* **template:** sync harmon-devkit skills to v0.15.1 ([#511](https://github.com/evanharmon1/harmon-init/issues/511)) ([fae068a](https://github.com/evanharmon1/harmon-init/commit/fae068a57f0345e79c2ddc9f87511605c6858f44))

## [4.10.1](https://github.com/evanharmon1/harmon-init/compare/v4.10.0...v4.10.1) (2026-08-01)


### Bug Fixes

* **template:** sync harmon-devkit skills to v0.15.0 ([#509](https://github.com/evanharmon1/harmon-init/issues/509)) ([1c7ba84](https://github.com/evanharmon1/harmon-init/commit/1c7ba841a3ebe63696aaf3d2ee85a8104a1721ac))
* **test:** sanitize GH_APP_SLUG in devcontainer image automation fixture ([#507](https://github.com/evanharmon1/harmon-init/issues/507)) ([08cd953](https://github.com/evanharmon1/harmon-init/commit/08cd95363496e2cb54c0419fba1a90a559fdb993))

## [4.10.0](https://github.com/evanharmon1/harmon-init/compare/v4.9.1...v4.10.0) (2026-08-01)


### Features

* rewrite GitHub SSH URLs to HTTPS in devcontainers ([#500](https://github.com/evanharmon1/harmon-init/issues/500)) ([ea005c3](https://github.com/evanharmon1/harmon-init/commit/ea005c33b7f61bc82e644f33f9aa24bb05fef24a))


### Bug Fixes

* cover every GitHub SSH endpoint form in devcontainer rewrite ([#506](https://github.com/evanharmon1/harmon-init/issues/506)) ([70df340](https://github.com/evanharmon1/harmon-init/commit/70df340c0952b6c57c206d5660764a0409ab6a6a))
* **template:** sync harmon-devkit skills to v0.14.0 ([#502](https://github.com/evanharmon1/harmon-init/issues/502)) ([07292a0](https://github.com/evanharmon1/harmon-init/commit/07292a09eaf233d08163dce264a2de8c9be9e719))

## [4.9.1](https://github.com/evanharmon1/harmon-init/compare/v4.9.0...v4.9.1) (2026-07-31)


### Bug Fixes

* **template:** sync harmon-devkit skills to v0.13.2 ([#498](https://github.com/evanharmon1/harmon-init/issues/498)) ([ed53bfc](https://github.com/evanharmon1/harmon-init/commit/ed53bfc9a7349751e345f1e572dd2e79af8831ee))

## [4.9.0](https://github.com/evanharmon1/harmon-init/compare/v4.8.6...v4.9.0) (2026-07-31)


### Features

* add opt-in alternative Claude Code model providers to devcontainers ([#492](https://github.com/evanharmon1/harmon-init/issues/492)) ([6ef79c8](https://github.com/evanharmon1/harmon-init/commit/6ef79c8be27488531e6315b6a122c1e386a03dca))


### Bug Fixes

* **template:** require current-head Codex shepherd completion ([#493](https://github.com/evanharmon1/harmon-init/issues/493)) ([d2bc365](https://github.com/evanharmon1/harmon-init/commit/d2bc3659f69cab185343d849d2df9fe20eced0ac))

## [4.8.6](https://github.com/evanharmon1/harmon-init/compare/v4.8.5...v4.8.6) (2026-07-30)


### Bug Fixes

* **docs:** grant bot PAT Projects write so org-repo claims can move cards ([#485](https://github.com/evanharmon1/harmon-init/issues/485)) ([a2ab025](https://github.com/evanharmon1/harmon-init/commit/a2ab0257b8b2a1576e5fd37393479b47aba5078c))
* **template:** add changelog coverage detector for release-please merge races ([#482](https://github.com/evanharmon1/harmon-init/issues/482)) ([#488](https://github.com/evanharmon1/harmon-init/issues/488)) ([7c0b7b9](https://github.com/evanharmon1/harmon-init/commit/7c0b7b9cc5a5409426c819f299603bc389bf9d03))

## [4.8.5](https://github.com/evanharmon1/harmon-init/compare/v4.8.4...v4.8.5) (2026-07-30)


### Bug Fixes

* **template:** sync harmon-devkit skills to v0.13.1 ([#479](https://github.com/evanharmon1/harmon-init/issues/479)) ([9af620e](https://github.com/evanharmon1/harmon-init/commit/9af620e2015ff1a56d9313f7d70d10d1060d6101))

## [4.8.4](https://github.com/evanharmon1/harmon-init/compare/v4.8.3...v4.8.4) (2026-07-30)


### Bug Fixes

* **template:** make a missing project scope visible before a claim depends on it ([#474](https://github.com/evanharmon1/harmon-init/issues/474)) ([f2c3bec](https://github.com/evanharmon1/harmon-init/commit/f2c3becb8169fee412a0a58d64c5f9a2d2b82538))

## [4.8.3](https://github.com/evanharmon1/harmon-init/compare/v4.8.2...v4.8.3) (2026-07-30)


### Bug Fixes

* **template:** sync harmon-devkit skills to v0.13.0 ([#472](https://github.com/evanharmon1/harmon-init/issues/472)) ([275c10e](https://github.com/evanharmon1/harmon-init/commit/275c10e53362b3a3c269a07e29b0431fb52c5780))

## [4.8.2](https://github.com/evanharmon1/harmon-init/compare/v4.8.1...v4.8.2) (2026-07-29)


### Bug Fixes

* **codex-review:** review commits and uncommitted work in one scope ([#462](https://github.com/evanharmon1/harmon-init/issues/462)) ([b0e9404](https://github.com/evanharmon1/harmon-init/commit/b0e94046979dc93a0a19e49ec34fed1238802caf))
* **codex-review:** warn when --base lags an upstream carried into the branch ([#463](https://github.com/evanharmon1/harmon-init/issues/463)) ([7570022](https://github.com/evanharmon1/harmon-init/commit/7570022330a11449d3c9b8e59514d563afb956c4)), closes [#454](https://github.com/evanharmon1/harmon-init/issues/454)
* **template:** distinguish self-referential review loops from shepherd ([#471](https://github.com/evanharmon1/harmon-init/issues/471)) ([236a0f4](https://github.com/evanharmon1/harmon-init/commit/236a0f4375a267155a84a27458506e7cd0368dcc))
* **template:** step back when review rounds start attacking their own fixes ([#459](https://github.com/evanharmon1/harmon-init/issues/459)) ([5e602bb](https://github.com/evanharmon1/harmon-init/commit/5e602bb9c397ddb065b0823e935621cddbf61def))

## [4.8.1](https://github.com/evanharmon1/harmon-init/compare/v4.8.0...v4.8.1) (2026-07-29)


### Bug Fixes

* **template:** sync harmon-devkit skills to v0.12.0 ([#457](https://github.com/evanharmon1/harmon-init/issues/457)) ([09ac4a3](https://github.com/evanharmon1/harmon-init/commit/09ac4a382fc6064cca3ef188baaecc4eb292bd4f))

## [4.8.0](https://github.com/evanharmon1/harmon-init/compare/v4.7.2...v4.8.0) (2026-07-29)


### Features

* **template:** add the agent: label family so a claim is visible off the board ([#445](https://github.com/evanharmon1/harmon-init/issues/445)) ([7125af2](https://github.com/evanharmon1/harmon-init/commit/7125af22b039de50a8787ffb75e01e28dcf8706b))


### Bug Fixes

* **codex-review:** warn that challenge/review rounds outrun agent tool timeouts ([#453](https://github.com/evanharmon1/harmon-init/issues/453)) ([2b4dfa2](https://github.com/evanharmon1/harmon-init/commit/2b4dfa287d829ab86a913452bc135c6a34485f4f))
* **template:** refuse an empty-diff codex review instead of passing it off as clean ([#452](https://github.com/evanharmon1/harmon-init/issues/452)) ([4827b79](https://github.com/evanharmon1/harmon-init/commit/4827b799885804fabdd85f890ad643aa4f042a42)), closes [#448](https://github.com/evanharmon1/harmon-init/issues/448)
* **template:** route agents into /shepherd and mark checks-green non-terminal ([#449](https://github.com/evanharmon1/harmon-init/issues/449)) ([af39f9b](https://github.com/evanharmon1/harmon-init/commit/af39f9bbff9efbc3fc6ed913de157c0ef366f06a))
* warn instead of aborting when a reused board's Status field is not a single-select ([#450](https://github.com/evanharmon1/harmon-init/issues/450)) ([3de3afc](https://github.com/evanharmon1/harmon-init/commit/3de3afc3fa2afc7bfb9e0e0d508a390b7f745d2f)), closes [#447](https://github.com/evanharmon1/harmon-init/issues/447)

## [4.7.2](https://github.com/evanharmon1/harmon-init/compare/v4.7.1...v4.7.2) (2026-07-28)


### Bug Fixes

* append missing starter options to existing GitHub single-select fields ([#440](https://github.com/evanharmon1/harmon-init/issues/440)) ([e235d43](https://github.com/evanharmon1/harmon-init/commit/e235d430c99d74f7b5170eb5aea79ba2b241c2fa))
* **deps:** update devcontainer ([#405](https://github.com/evanharmon1/harmon-init/issues/405)) ([78dbea3](https://github.com/evanharmon1/harmon-init/commit/78dbea3e9aaca5893f09d97498311fe38aa105d5))
* **devcontainer:** install task from a pinned release instead of the go-task Feature ([#438](https://github.com/evanharmon1/harmon-init/issues/438)) ([0421d21](https://github.com/evanharmon1/harmon-init/commit/0421d214fd436e6a4e9574c1bde7295963160eee)), closes [#427](https://github.com/evanharmon1/harmon-init/issues/427)
* **template:** sync harmon-devkit skills to v0.11.1 ([#441](https://github.com/evanharmon1/harmon-init/issues/441)) ([3ee4938](https://github.com/evanharmon1/harmon-init/commit/3ee4938ed036ba501659e5f0178818414c28a83d))
* time-box the devcontainer config check so a wedged container runtime cannot stall task verify ([#433](https://github.com/evanharmon1/harmon-init/issues/433)) ([e37288f](https://github.com/evanharmon1/harmon-init/commit/e37288fbaadf2d3d91f8d126aea1a8b19cd17984)), closes [#424](https://github.com/evanharmon1/harmon-init/issues/424)

## [4.7.1](https://github.com/evanharmon1/harmon-init/compare/v4.7.0...v4.7.1) (2026-07-28)


### Bug Fixes

* keep Renovate bumps atomic across dogfood twins ([#431](https://github.com/evanharmon1/harmon-init/issues/431)) ([3b488c1](https://github.com/evanharmon1/harmon-init/commit/3b488c1b65c0b3bef4bb0af1401c69ac06b947c1))
* **template:** sync harmon-devkit skills to v0.11.0 ([#429](https://github.com/evanharmon1/harmon-init/issues/429)) ([aa0d066](https://github.com/evanharmon1/harmon-init/commit/aa0d06619d54ef643fde648c66afcef56c06b78c))

## [4.7.0](https://github.com/evanharmon1/harmon-init/compare/v4.6.1...v4.7.0) (2026-07-28)


### Features

* default dev containers to Claude Opus 5 ([#420](https://github.com/evanharmon1/harmon-init/issues/420)) ([d9532a9](https://github.com/evanharmon1/harmon-init/commit/d9532a96996184883c9374b68430e028b2e8fd35)), closes [#372](https://github.com/evanharmon1/harmon-init/issues/372)
* gate challenge/review on P0+P1 only, defer P2s to the PR stage ([#421](https://github.com/evanharmon1/harmon-init/issues/421)) ([ca0a9d4](https://github.com/evanharmon1/harmon-init/commit/ca0a9d4a684a381c6fa986201f9174da4ba0d2ff))
* seed Domain and Layer across the GitHub issue-field, project-field, and label taxonomy ([#422](https://github.com/evanharmon1/harmon-init/issues/422)) ([bff19bb](https://github.com/evanharmon1/harmon-init/commit/bff19bb22ea087a7ebef67f337a34f87f7ceb180)), closes [#365](https://github.com/evanharmon1/harmon-init/issues/365)

## [4.6.1](https://github.com/evanharmon1/harmon-init/compare/v4.6.0...v4.6.1) (2026-07-28)


### Bug Fixes

* **template:** sync harmon-devkit skills to v0.10.0 ([#418](https://github.com/evanharmon1/harmon-init/issues/418)) ([71a6f69](https://github.com/evanharmon1/harmon-init/commit/71a6f69371314fda48c13f610fb3b5cd238dbf90))

## [4.6.0](https://github.com/evanharmon1/harmon-init/compare/v4.5.0...v4.6.0) (2026-07-28)


### Features

* **template:** gate e2e in task ci and add a codegen guard ([#417](https://github.com/evanharmon1/harmon-init/issues/417)) ([b63da78](https://github.com/evanharmon1/harmon-init/commit/b63da786b08292827d45158f24835513a4a87009))
* vendor the universal skill category in harmon-init itself ([#416](https://github.com/evanharmon1/harmon-init/issues/416)) ([de27807](https://github.com/evanharmon1/harmon-init/commit/de27807a2c13f88781ef25b469aff22396bcaa32))


### Bug Fixes

* guard that both skills-sync manifests pin the same tag ([#415](https://github.com/evanharmon1/harmon-init/issues/415)) ([901df44](https://github.com/evanharmon1/harmon-init/commit/901df44abb6ca38d4e4df83f4c870ec620065c90))
* stop tracking the devcontainer feature lockfile ([#410](https://github.com/evanharmon1/harmon-init/issues/410)) ([11c8dd8](https://github.com/evanharmon1/harmon-init/commit/11c8dd8f02f65d8f02968c9f8499c590711b85f8)), closes [#375](https://github.com/evanharmon1/harmon-init/issues/375)

## [4.5.0](https://github.com/evanharmon1/harmon-init/compare/v4.4.1...v4.5.0) (2026-07-27)


### Features

* give the dev container the host Claude Code status line ([#390](https://github.com/evanharmon1/harmon-init/issues/390)) ([b871463](https://github.com/evanharmon1/harmon-init/commit/b871463a098ea51b5a14bce7ae14994125c4a5c9))
* lint Terraform with TFLint and pinned Checkov ([#391](https://github.com/evanharmon1/harmon-init/issues/391)) ([a97264f](https://github.com/evanharmon1/harmon-init/commit/a97264f1c2310242755e5f1e5c60e45a81c7929f))
* make terraform-verify reportable on every event ([#397](https://github.com/evanharmon1/harmon-init/issues/397)) ([6cd3377](https://github.com/evanharmon1/harmon-init/commit/6cd3377377bc0f9f8d496fdfd12d4adbfd1e833a)), closes [#385](https://github.com/evanharmon1/harmon-init/issues/385)
* require terraform-verify for Terraform repos ([#399](https://github.com/evanharmon1/harmon-init/issues/399)) ([25342f1](https://github.com/evanharmon1/harmon-init/commit/25342f17215d54c4d0281cbcd4f828d3c640ff80))
* **template:** ship Terraform provider-lock discipline ([#395](https://github.com/evanharmon1/harmon-init/issues/395)) ([23aadae](https://github.com/evanharmon1/harmon-init/commit/23aadae39001a67435a63090690cb0b03ef5f89a))


### Bug Fixes

* install file in the devcontainer and fail loudly without it ([#381](https://github.com/evanharmon1/harmon-init/issues/381)) ([bcef852](https://github.com/evanharmon1/harmon-init/commit/bcef852e080b630ace55de7144c5fec8f953478d))
* require the Terraform provider lock to reach the commit ([#396](https://github.com/evanharmon1/harmon-init/issues/396)) ([41026c4](https://github.com/evanharmon1/harmon-init/commit/41026c43a6e6ece3860c4046216c2cf13622ef49)), closes [#385](https://github.com/evanharmon1/harmon-init/issues/385)
* sync harmon-devkit skills to v0.8.7 ([#373](https://github.com/evanharmon1/harmon-init/issues/373)) ([13630e6](https://github.com/evanharmon1/harmon-init/commit/13630e67c3b294662ce43d0112820da7c3ec8d34))
* sync root dogfood with the template and repair the .vscode whitelist ([#378](https://github.com/evanharmon1/harmon-init/issues/378)) ([98e1967](https://github.com/evanharmon1/harmon-init/commit/98e196746e5a07f664ef7b04960fbd0f0e553a51))
* **template:** stop a merged Terraform change from going unapplied ([#401](https://github.com/evanharmon1/harmon-init/issues/401)) ([3a9b890](https://github.com/evanharmon1/harmon-init/commit/3a9b890ab47ecff22fc51d5d8ef1ac64d93650b5))
* **template:** stop trailing block tags from joining the next rendered line ([#383](https://github.com/evanharmon1/harmon-init/issues/383)) ([7fec834](https://github.com/evanharmon1/harmon-init/commit/7fec8346e9b7a220060a56399503df8403db40be))
* **template:** sync harmon-devkit skills to v0.9.0 ([#409](https://github.com/evanharmon1/harmon-init/issues/409)) ([0456ad1](https://github.com/evanharmon1/harmon-init/commit/0456ad1a883590c481f7deee3a53db487d4c1a36))

## [4.4.1](https://github.com/evanharmon1/harmon-init/compare/v4.4.0...v4.4.1) (2026-07-24)


### Bug Fixes

* **lint:** guard against ansible_managed outside .j2 templates ([#368](https://github.com/evanharmon1/harmon-init/issues/368)) ([586813a](https://github.com/evanharmon1/harmon-init/commit/586813a37146c9257199efd322d9c63034a300de))
* make CodeRabbit an opt-in integration ([#367](https://github.com/evanharmon1/harmon-init/issues/367)) ([fb84d87](https://github.com/evanharmon1/harmon-init/commit/fb84d873ffbaf45c6d8131bb6b1f7ada1e644e14))
* mark generated checklists as human maintained ([#366](https://github.com/evanharmon1/harmon-init/issues/366)) ([96472b8](https://github.com/evanharmon1/harmon-init/commit/96472b84becf204350399e01161ed8203828fa96))

## [4.4.0](https://github.com/evanharmon1/harmon-init/compare/v4.3.1...v4.4.0) (2026-07-22)


### Features

* ship the CI result helper regression (test:ci-results) to generated repos ([#354](https://github.com/evanharmon1/harmon-init/issues/354)) ([fbd3ce6](https://github.com/evanharmon1/harmon-init/commit/fbd3ce6ae93c8734fd47bd6e30b076280d174de2))


### Bug Fixes

* bump harmon-devkit skills pin to v0.8.4 ([#361](https://github.com/evanharmon1/harmon-init/issues/361)) ([0c4d560](https://github.com/evanharmon1/harmon-init/commit/0c4d560833f40d0962e9c5d5382b08993fc6640d))
* install pnpm with Homebrew in generated repos ([#358](https://github.com/evanharmon1/harmon-init/issues/358)) ([641aa0e](https://github.com/evanharmon1/harmon-init/commit/641aa0ee19ae48a196eb7ca1a4cd62fc57fc6ff0))
* require per-thread replies to PR review comments in AGENTS.md ([#355](https://github.com/evanharmon1/harmon-init/issues/355)) ([2e9ac6d](https://github.com/evanharmon1/harmon-init/commit/2e9ac6d8fd929a29132d13039fd891e2307479df))

## [4.3.1](https://github.com/evanharmon1/harmon-init/compare/v4.3.0...v4.3.1) (2026-07-22)


### Bug Fixes

* keep shipped scripts clear of literal copier markers (standardize-repo scan) ([#350](https://github.com/evanharmon1/harmon-init/issues/350)) ([95ece24](https://github.com/evanharmon1/harmon-init/commit/95ece2404682e2ff646f9fcdbf15e4af00416ed8)), closes [#348](https://github.com/evanharmon1/harmon-init/issues/348)

## [4.3.0](https://github.com/evanharmon1/harmon-init/compare/v4.2.5...v4.3.0) (2026-07-22)


### Features

* add Codex second-model review (challenge/review tasks, stop-gate toggle) ([#345](https://github.com/evanharmon1/harmon-init/issues/345)) ([324651a](https://github.com/evanharmon1/harmon-init/commit/324651a2be69d145a5933779ffaa83893bb07beb))


### Bug Fixes

* **devcontainer:** mask the workspace .venv with a container-private volume ([#346](https://github.com/evanharmon1/harmon-init/issues/346)) ([f6ed86a](https://github.com/evanharmon1/harmon-init/commit/f6ed86a60aee76c932e4c83bbdb73f063d630ff1))

## [4.2.5](https://github.com/evanharmon1/harmon-init/compare/v4.2.4...v4.2.5) (2026-07-21)


### Bug Fixes

* **template:** tell generated repos to index their runbooks ([#340](https://github.com/evanharmon1/harmon-init/issues/340)) ([e48bd7c](https://github.com/evanharmon1/harmon-init/commit/e48bd7c53f5f2cbcbf4e900e72d76eff0f2a921c))

## [4.2.4](https://github.com/evanharmon1/harmon-init/compare/v4.2.3...v4.2.4) (2026-07-21)


### Bug Fixes

* **template:** document the devcontainer's known failure modes ([#337](https://github.com/evanharmon1/harmon-init/issues/337)) ([489a1c5](https://github.com/evanharmon1/harmon-init/commit/489a1c5f08e736cfa8539785b879a22d28f993c8))

## [4.2.3](https://github.com/evanharmon1/harmon-init/compare/v4.2.2...v4.2.3) (2026-07-21)


### Bug Fixes

* harden bootstrap tests, downloads, and agent/runner boundaries ([#335](https://github.com/evanharmon1/harmon-init/issues/335)) ([d3f57c2](https://github.com/evanharmon1/harmon-init/commit/d3f57c26d82a8187d5c578bf2e9944a619e4c01d))
* harden shell tooling, pins, and CI guards across both layers ([#334](https://github.com/evanharmon1/harmon-init/issues/334)) ([20d29f2](https://github.com/evanharmon1/harmon-init/commit/20d29f2ddbd6d4df7fea7f70a280c14c0e689e73))

## [4.2.2](https://github.com/evanharmon1/harmon-init/compare/v4.2.1...v4.2.2) (2026-07-20)


### Bug Fixes

* **devcontainer:** harden the devcontainer scripts against wedged Docker and unpinned CLI ([#333](https://github.com/evanharmon1/harmon-init/issues/333)) ([d836e10](https://github.com/evanharmon1/harmon-init/commit/d836e10b989f79503032466c125c1003d98b5ceb))
* **devcontainer:** probe tailscale through a shell in container asserts ([#330](https://github.com/evanharmon1/harmon-init/issues/330)) ([be32b00](https://github.com/evanharmon1/harmon-init/commit/be32b00b0b66ae43e6fb222d9ec363e3de83ca46))
* **template:** correct verified defects in generated repo tooling and defaults ([#332](https://github.com/evanharmon1/harmon-init/issues/332)) ([32ce6f2](https://github.com/evanharmon1/harmon-init/commit/32ce6f2eb56985d3a5f412c296c2a31fe2ca75a7))

## [4.2.1](https://github.com/evanharmon1/harmon-init/compare/v4.2.0...v4.2.1) (2026-07-20)


### Bug Fixes

* **template:** sync harmon-devkit skills to v0.8.2 ([#325](https://github.com/evanharmon1/harmon-init/issues/325)) ([ee03bc0](https://github.com/evanharmon1/harmon-init/commit/ee03bc06f720c1580ab3199f83212f0c0fc6f2e7))

## [4.2.0](https://github.com/evanharmon1/harmon-init/compare/v4.1.2...v4.2.0) (2026-07-20)


### Features

* make CodeQL intent explicit and CI aggregates fail closed ([#320](https://github.com/evanharmon1/harmon-init/issues/320)) ([93537d3](https://github.com/evanharmon1/harmon-init/commit/93537d3faa2378cf508fcb8867b6338e52eaec3c))


### Bug Fixes

* correct generated template rendering ([#318](https://github.com/evanharmon1/harmon-init/issues/318)) ([991f328](https://github.com/evanharmon1/harmon-init/commit/991f328e232bc4d9bb0d2dd44ffd5976be2481cc))
* make shell formatting path-safe ([#319](https://github.com/evanharmon1/harmon-init/issues/319)) ([88698eb](https://github.com/evanharmon1/harmon-init/commit/88698eb0144c127258ac1247bfa1e2faf3be924c))

## [4.1.2](https://github.com/evanharmon1/harmon-init/compare/v4.1.1...v4.1.2) (2026-07-19)


### Bug Fixes

* **template:** align design handoff bundle wording with the renamed skill ([#321](https://github.com/evanharmon1/harmon-init/issues/321)) ([0ae369c](https://github.com/evanharmon1/harmon-init/commit/0ae369c513a2c64cd7cc13fade48dc84403eae04))

## [4.1.1](https://github.com/evanharmon1/harmon-init/compare/v4.1.0...v4.1.1) (2026-07-18)


### Bug Fixes

* update harmon-devkit skills to v0.7.2 ([#313](https://github.com/evanharmon1/harmon-init/issues/313)) ([7fcee68](https://github.com/evanharmon1/harmon-init/commit/7fcee68dbdcf8d7cba353af462254c5f23266bf5))

## [4.1.0](https://github.com/evanharmon1/harmon-init/compare/v4.0.2...v4.1.0) (2026-07-18)


### Features

* **ci:** guard release-worthy content against non-releasing PR titles ([#311](https://github.com/evanharmon1/harmon-init/issues/311)) ([1bde59d](https://github.com/evanharmon1/harmon-init/commit/1bde59de0b949451160aeb2f0df88fdea54e1919))

## [4.0.2](https://github.com/evanharmon1/harmon-init/compare/v4.0.1...v4.0.2) (2026-07-17)


### Bug Fixes

* **foreman:** harden review and execution boundaries ([#309](https://github.com/evanharmon1/harmon-init/issues/309)) ([cc2f8da](https://github.com/evanharmon1/harmon-init/commit/cc2f8da9bc0815d3214be60f7d168a24628da101))

## [4.0.1](https://github.com/evanharmon1/harmon-init/compare/v4.0.0...v4.0.1) (2026-07-17)


### Bug Fixes

* **ci:** harden shared setup and Semgrep wrapper ([#307](https://github.com/evanharmon1/harmon-init/issues/307)) ([69e6faa](https://github.com/evanharmon1/harmon-init/commit/69e6faa05c9fd6f0bed371d9dc75e99819112f45))

## [4.0.0](https://github.com/evanharmon1/harmon-init/compare/v3.29.1...v4.0.0) (2026-07-17)


### ⚠ BREAKING CHANGES

* **taskfile:** `task verify` now runs the test suite - it is the definition-of-done gate, not the <1-minute fast gate. Use `task check` for the fast inner loop; hooks are unaffected (they already call granular targets). Consumers pick this up via `copier update`.

### Features

* **taskfile:** verify becomes the definition-of-done gate; check is the fast gate ([#304](https://github.com/evanharmon1/harmon-init/issues/304)) ([f4a3138](https://github.com/evanharmon1/harmon-init/commit/f4a3138b4d6be11ce3965b4d5c6d613aca3a7ce4))


### Bug Fixes

* **devcontainer:** install yamllint in the devcontainer image ([#305](https://github.com/evanharmon1/harmon-init/issues/305)) ([6a36125](https://github.com/evanharmon1/harmon-init/commit/6a36125e4476400007c125a62b67ab02c1116e7d))

## [3.29.1](https://github.com/evanharmon1/harmon-init/compare/v3.29.0...v3.29.1) (2026-07-17)


### Miscellaneous Chores

* **skills:** sync standardize-repo from devkit v0.7.0 ([#302](https://github.com/evanharmon1/harmon-init/issues/302)) ([2c47aca](https://github.com/evanharmon1/harmon-init/commit/2c47acafd79d8eecb198e55d873db35dae00a741))

## [3.29.0](https://github.com/evanharmon1/harmon-init/compare/v3.28.0...v3.29.0) (2026-07-17)


### Features

* **renovate:** track harmon-devkit skill releases ([#300](https://github.com/evanharmon1/harmon-init/issues/300)) ([d78a906](https://github.com/evanharmon1/harmon-init/commit/d78a906254b780366092be571ad2ba361a0130cb))
* **security:** establish tiered repository scanning policy ([#299](https://github.com/evanharmon1/harmon-init/issues/299)) ([6d14b6b](https://github.com/evanharmon1/harmon-init/commit/6d14b6bd451add59c18d6808c57fdcc6e3ee16ce))


### Bug Fixes

* **ci:** remove paid Harden Runner dependency ([#298](https://github.com/evanharmon1/harmon-init/issues/298)) ([33095c0](https://github.com/evanharmon1/harmon-init/commit/33095c00691f32a4795150ed7d25dc8b0e704e8c))

## [3.28.0](https://github.com/evanharmon1/harmon-init/compare/v3.27.0...v3.28.0) (2026-07-15)


### Features

* **ci:** fold the review-phase hardening back into the template ([#294](https://github.com/evanharmon1/harmon-init/issues/294)) ([e03e2fe](https://github.com/evanharmon1/harmon-init/commit/e03e2fe68e5140e7c843d3c90dcae95f166dd2cb))

## [3.27.0](https://github.com/evanharmon1/harmon-init/compare/v3.26.1...v3.27.0) (2026-07-15)


### Features

* **ci:** explicit claude sender allowlist (configurable members) instead of org membership ([#293](https://github.com/evanharmon1/harmon-init/issues/293)) ([601eb24](https://github.com/evanharmon1/harmon-init/commit/601eb244c5e3bac62917d724d6fee32b132ecbf3))
* **ci:** shared setup composite action + hardened claude-implement; ADR for release-gated static-site deploys ([#291](https://github.com/evanharmon1/harmon-init/issues/291)) ([7502958](https://github.com/evanharmon1/harmon-init/commit/75029587eda4fb89b335268b15755a09abc3b07a))

## [3.26.1](https://github.com/evanharmon1/harmon-init/compare/v3.26.0...v3.26.1) (2026-07-13)


### Bug Fixes

* **template:** harden sync-skills dest against absolute/traversal paths ([#282](https://github.com/evanharmon1/harmon-init/issues/282)) ([1f995c0](https://github.com/evanharmon1/harmon-init/commit/1f995c070788b813dfc8a250e56c5dfda011bbb5))

## [3.26.0](https://github.com/evanharmon1/harmon-init/compare/v3.25.0...v3.26.0) (2026-07-13)


### Features

* foreman v1 — deterministic supervisor for milestone-driven agent dispatch ([#277](https://github.com/evanharmon1/harmon-init/issues/277)) ([b77d3c1](https://github.com/evanharmon1/harmon-init/commit/b77d3c15a41f10f16d8e075417b667aadd2f26f9))


### Bug Fixes

* **template:** review-findings batch — checkout hardening, secret-helper guards, a11y 2.2 tags ([#276](https://github.com/evanharmon1/harmon-init/issues/276)) ([bb67c3f](https://github.com/evanharmon1/harmon-init/commit/bb67c3f70b0c969468c47293b3504c20ce3f990e))

## [3.25.0](https://github.com/evanharmon1/harmon-init/compare/v3.24.0...v3.25.0) (2026-07-12)


### Features

* **template:** local-skill-safe skills sync + v3.24 sweep retro fixes ([#271](https://github.com/evanharmon1/harmon-init/issues/271)) ([def26af](https://github.com/evanharmon1/harmon-init/commit/def26af07275a4037517610fb3a8cdc56551fdc3))

## [3.24.0](https://github.com/evanharmon1/harmon-init/compare/v3.23.0...v3.24.0) (2026-07-12)


### Features

* **template:** web-app retro from omator — secrets, e2e guard, ESLint 10, renovate jinja pins ([#269](https://github.com/evanharmon1/harmon-init/issues/269)) ([9e222f4](https://github.com/evanharmon1/harmon-init/commit/9e222f4a1f1005ab020ed3851aa87eda48ff18c0))

## [3.23.0](https://github.com/evanharmon1/harmon-init/compare/v3.22.0...v3.23.0) (2026-07-12)


### Features

* **template:** vendor shared agent skills from harmon-devkit ([#267](https://github.com/evanharmon1/harmon-init/issues/267)) ([93b2300](https://github.com/evanharmon1/harmon-init/commit/93b2300f9259503540e100af12610c5f3538d5ce))

## [3.22.0](https://github.com/evanharmon1/harmon-init/compare/v3.21.2...v3.22.0) (2026-07-11)


### Features

* **template:** add axe-core a11y checks for web-app (Playwright, non-blocking) ([#259](https://github.com/evanharmon1/harmon-init/issues/259)) ([f9abd2c](https://github.com/evanharmon1/harmon-init/commit/f9abd2cddfd074f8ee9bed04b4c0ca4d2654f159)), closes [#199](https://github.com/evanharmon1/harmon-init/issues/199)
* **template:** extend axe-core a11y checks to web-astro (mirror web-app) ([#263](https://github.com/evanharmon1/harmon-init/issues/263)) ([5d098dc](https://github.com/evanharmon1/harmon-init/commit/5d098dc8d172b61febd5992a89f518bae93bfe8d)), closes [#262](https://github.com/evanharmon1/harmon-init/issues/262)

## [3.21.2](https://github.com/evanharmon1/harmon-init/compare/v3.21.1...v3.21.2) (2026-07-07)


### Bug Fixes

* **template:** guard build task on fresh scaffold + wrap long desc lines ([#255](https://github.com/evanharmon1/harmon-init/issues/255)) ([6563172](https://github.com/evanharmon1/harmon-init/commit/65631722adb703572605143e2ea71272a60e8804))

## [3.21.1](https://github.com/evanharmon1/harmon-init/compare/v3.21.0...v3.21.1) (2026-07-07)


### Bug Fixes

* **template:** manifest freeze + nested eslint ignores + pnpm key fix ([#252](https://github.com/evanharmon1/harmon-init/issues/252)) ([7be3503](https://github.com/evanharmon1/harmon-init/commit/7be35036a4102abfa5a3e1bcb109c1530cbcbe1a))

## [3.21.0](https://github.com/evanharmon1/harmon-init/compare/v3.20.2...v3.21.0) (2026-07-06)


### Features

* **template:** make fresh web-astro repos deploy-ready + pushable ([#248](https://github.com/evanharmon1/harmon-init/issues/248)) ([ab22c8b](https://github.com/evanharmon1/harmon-init/commit/ab22c8bcb235547c0d6c83572b535cc4ffcd1baf))

## [3.20.2](https://github.com/evanharmon1/harmon-init/compare/v3.20.1...v3.20.2) (2026-07-06)


### Bug Fixes

* **template:** ignore terraform state and tfvars (can contain secrets) ([#243](https://github.com/evanharmon1/harmon-init/issues/243)) ([f85bc73](https://github.com/evanharmon1/harmon-init/commit/f85bc73374ce99e08153dd0dca8533a08be9a351))

## [3.20.1](https://github.com/evanharmon1/harmon-init/compare/v3.20.0...v3.20.1) (2026-07-06)


### Bug Fixes

* **template:** web-astro .prettierignore ignores transient scratch files ([#240](https://github.com/evanharmon1/harmon-init/issues/240)) ([0d96584](https://github.com/evanharmon1/harmon-init/commit/0d965849c2baede23dfa248b160d85d0519c3189))

## [3.20.0](https://github.com/evanharmon1/harmon-init/compare/v3.19.0...v3.20.0) (2026-07-05)


### Features

* **agents:** hard rule — no unprompted password-manager writes ([#230](https://github.com/evanharmon1/harmon-init/issues/230)) ([f69a78c](https://github.com/evanharmon1/harmon-init/commit/f69a78cb014d8a7bc22bee9041ce0cf8da0bdef8))

## [3.19.0](https://github.com/evanharmon1/harmon-init/compare/v3.18.1...v3.19.0) (2026-07-05)


### Features

* **ci:** runtime CI_RUNS_ON runner switch in generated workflows ([#227](https://github.com/evanharmon1/harmon-init/issues/227)) ([c1459dc](https://github.com/evanharmon1/harmon-init/commit/c1459dc7c47d60daff94e66e76f1ebf4ef91947b))
* **deploy:** upstream the proven deployment strategies into the template ([#229](https://github.com/evanharmon1/harmon-init/issues/229)) ([acebc94](https://github.com/evanharmon1/harmon-init/commit/acebc94119942120ec7af7aa62be67013e982536))

## [3.18.1](https://github.com/evanharmon1/harmon-init/compare/v3.18.0...v3.18.1) (2026-07-04)


### Bug Fixes

* **template:** lefthook prettier hook excludes .meta/*.md vault symlinks ([#225](https://github.com/evanharmon1/harmon-init/issues/225)) ([5289927](https://github.com/evanharmon1/harmon-init/commit/528992708ef09514a478e11e0b36b7bcdae58920))

## [3.18.0](https://github.com/evanharmon1/harmon-init/compare/v3.17.0...v3.18.0) (2026-07-04)


### Features

* **template:** per-file lint-hygiene exemptions via .lint-hygiene-ignore ([#222](https://github.com/evanharmon1/harmon-init/issues/222)) ([cf5a3d3](https://github.com/evanharmon1/harmon-init/commit/cf5a3d37fbfaab47ee96be7a1c7f4a8b45352838)), closes [#213](https://github.com/evanharmon1/harmon-init/issues/213)

## [3.17.0](https://github.com/evanharmon1/harmon-init/compare/v3.16.0...v3.17.0) (2026-07-04)


### Features

* **template:** add a summable Size project number field (Fibonacci points) ([#214](https://github.com/evanharmon1/harmon-init/issues/214)) ([c6c40f6](https://github.com/evanharmon1/harmon-init/commit/c6c40f6ebc660c8ba48a4e453ef3c647346e852b))
* **template:** agents must ask before merging to main (convention + settings backstop) ([#221](https://github.com/evanharmon1/harmon-init/issues/221)) ([f3a0779](https://github.com/evanharmon1/harmon-init/commit/f3a0779a3de5ed52f7f2041e526f55cd89dcc0c1))
* **template:** shield design-handoff bundles under specs/ + mobile Playwright convention ([#219](https://github.com/evanharmon1/harmon-init/issues/219)) ([ef83be2](https://github.com/evanharmon1/harmon-init/commit/ef83be24a4d40c48ce3015616ce0e5dc8153ac6c))


### Bug Fixes

* **template:** harden web-astro validators (lychee root-dir, JSON-LD origin check) ([#218](https://github.com/evanharmon1/harmon-init/issues/218)) ([3d4aa67](https://github.com/evanharmon1/harmon-init/commit/3d4aa67de0c372c1a82242c4b135b0865f812ce8))

## [3.16.0](https://github.com/evanharmon1/harmon-init/compare/v3.15.2...v3.16.0) (2026-07-03)


### Features

* **template:** upstream downstream-pioneered install + markdownlint hardening ([#210](https://github.com/evanharmon1/harmon-init/issues/210)) ([528b903](https://github.com/evanharmon1/harmon-init/commit/528b903a44680cf6077b4004861ab5163517bc4d))


### Bug Fixes

* **template:** setup-github-project [#205](https://github.com/evanharmon1/harmon-init/issues/205) parity + stale SNYK_TOKEN setup check ([#209](https://github.com/evanharmon1/harmon-init/issues/209)) ([48dda0a](https://github.com/evanharmon1/harmon-init/commit/48dda0a38cf97860ac746bf83b304adcfadbddea))

## [3.15.2](https://github.com/evanharmon1/harmon-init/compare/v3.15.1...v3.15.2) (2026-07-03)


### Bug Fixes

* **scripts:** correct jq membership test in Status sync ([#205](https://github.com/evanharmon1/harmon-init/issues/205)) ([be41dff](https://github.com/evanharmon1/harmon-init/commit/be41dfff8902a5193cc41e3f48d1b676550e5e29))

## [3.15.1](https://github.com/evanharmon1/harmon-init/compare/v3.15.0...v3.15.1) (2026-07-03)


### Bug Fixes

* add required priority key to Agent issue-field options ([#203](https://github.com/evanharmon1/harmon-init/issues/203)) ([afe577e](https://github.com/evanharmon1/harmon-init/commit/afe577ea72e0d1a62b923dbffcbfe9fb11315983))

## [3.15.0](https://github.com/evanharmon1/harmon-init/compare/v3.14.0...v3.15.0) (2026-07-03)


### Features

* **template:** direnv secrets via .envrc.tpl + op inject ([#195](https://github.com/evanharmon1/harmon-init/issues/195)) ([1370d6c](https://github.com/evanharmon1/harmon-init/commit/1370d6cad602c256d499babb46b6b88df072e372))
* **template:** security scanning strategy (SAST/SCA/secrets/audits) + Snyk optional/local ([#197](https://github.com/evanharmon1/harmon-init/issues/197)) ([dab73ab](https://github.com/evanharmon1/harmon-init/commit/dab73ab1c6f08d3dd652de31d02b5d11698ad1f3))

## [3.14.0](https://github.com/evanharmon1/harmon-init/compare/v3.13.0...v3.14.0) (2026-07-02)


### Features

* **template:** status:setup audits the GitHub PM setup tasks ([#192](https://github.com/evanharmon1/harmon-init/issues/192)) ([ac7d8d2](https://github.com/evanharmon1/harmon-init/commit/ac7d8d2eda878fdd1660c5517f02d37981f77ea9))

## [3.13.0](https://github.com/evanharmon1/harmon-init/compare/v3.12.0...v3.13.0) (2026-07-02)


### Features

* **template:** GitHub board/issue configuration — Status pipeline, issue fields, labels ([#189](https://github.com/evanharmon1/harmon-init/issues/189)) ([a74b162](https://github.com/evanharmon1/harmon-init/commit/a74b16277a7a8e0318aa63ef53319468d3db86ca))
* **template:** issue Forms + org issue-types + issue/commit/release taxonomy ([#190](https://github.com/evanharmon1/harmon-init/issues/190)) ([de58884](https://github.com/evanharmon1/harmon-init/commit/de58884a17f3690b01a2048694c9711e6793e35c))
* **template:** resolve + name the org/user project reliably (ORG_PROJECT_ID + login titles) ([#185](https://github.com/evanharmon1/harmon-init/issues/185)) ([62a828a](https://github.com/evanharmon1/harmon-init/commit/62a828aadc4a4391c927bb8c44659618c2c10ccd))

## [3.12.0](https://github.com/evanharmon1/harmon-init/compare/v3.11.0...v3.12.0) (2026-07-01)


### Features

* **template:** add idempotent setup:github-project task + script ([#184](https://github.com/evanharmon1/harmon-init/issues/184)) ([43fad93](https://github.com/evanharmon1/harmon-init/commit/43fad938eea4f2dcbde4806bad046c203e2a2ef2))
* **template:** add project-management doc gated by new copier question ([#182](https://github.com/evanharmon1/harmon-init/issues/182)) ([719605d](https://github.com/evanharmon1/harmon-init/commit/719605d133a27ed6b4d5dfbeea636342a6d88dda))
* **template:** split .meta Bunch/Obsidian tasks into add + install ([#175](https://github.com/evanharmon1/harmon-init/issues/175)) ([88253e3](https://github.com/evanharmon1/harmon-init/commit/88253e3664c660783732d960f516ab9c319ff111))

## [3.11.0](https://github.com/evanharmon1/harmon-init/compare/v3.10.0...v3.11.0) (2026-06-30)


### Features

* **template:** add web vscode extensions + restore effort-level comment ([#170](https://github.com/evanharmon1/harmon-init/issues/170)) ([42d441b](https://github.com/evanharmon1/harmon-init/commit/42d441b9dd748ff410d75c75fbbd69ec281339cc))
* **template:** ship + self-validate a web-app (TanStack Router + Convex) ESLint config ([#168](https://github.com/evanharmon1/harmon-init/issues/168)) ([e5f9874](https://github.com/evanharmon1/harmon-init/commit/e5f987401f053e9c6ef10653f936c1f33c756941))
* **template:** ship + self-validate a web-astro ESLint config ([#166](https://github.com/evanharmon1/harmon-init/issues/166)) ([76f0e50](https://github.com/evanharmon1/harmon-init/commit/76f0e50b3eb6514475beb9b97d29f46f01a37e34))
* **template:** validate the full web-astro toolchain in the fixture ([#167](https://github.com/evanharmon1/harmon-init/issues/167)) ([14641d7](https://github.com/evanharmon1/harmon-init/commit/14641d7368573e51b26d662479ce69e9507dc157))


### Bug Fixes

* **template:** let Prettier own *.mdx (markdownlint is .md-only) ([#163](https://github.com/evanharmon1/harmon-init/issues/163)) ([de2f189](https://github.com/evanharmon1/harmon-init/commit/de2f1890ff64b9d6ca3b64d3bcc8408e7b25b0ea))

## [3.10.0](https://github.com/evanharmon1/harmon-init/compare/v3.9.1...v3.10.0) (2026-06-29)


### Features

* **ci:** add verify gate to project-automation template ([#159](https://github.com/evanharmon1/harmon-init/issues/159)) ([a1fd5df](https://github.com/evanharmon1/harmon-init/commit/a1fd5dfcd337ced3324cda05cf310a8db41c282d))


### Bug Fixes

* **ci:** name project-automation gate project-automation-verify (not verify) ([#162](https://github.com/evanharmon1/harmon-init/issues/162)) ([0d1a9b2](https://github.com/evanharmon1/harmon-init/commit/0d1a9b2599e5d8ec28394b92bab4cbe0233d634a))
* **ci:** repair project-automation issue-link grep + document CLI key-setting ([#158](https://github.com/evanharmon1/harmon-init/issues/158)) ([47b2be6](https://github.com/evanharmon1/harmon-init/commit/47b2be625cff67f1eaf615650c9b332507f5ec6f))

## [3.9.1](https://github.com/evanharmon1/harmon-init/compare/v3.9.0...v3.9.1) (2026-06-28)


### Bug Fixes

* **template:** freeze .github/CODEOWNERS (don't clobber repo owners on adopt) ([#149](https://github.com/evanharmon1/harmon-init/issues/149)) ([9183ab3](https://github.com/evanharmon1/harmon-init/commit/9183ab3f6e96cf08587999954b0648635566b8bb))
* **template:** make lint:markdown a read-only gate (drop --fix) ([#151](https://github.com/evanharmon1/harmon-init/issues/151)) ([e86c00a](https://github.com/evanharmon1/harmon-init/commit/e86c00acb80575548287e5759afe5135c4a57270))

## [3.9.0](https://github.com/evanharmon1/harmon-init/compare/v3.8.0...v3.9.0) (2026-06-28)


### Features

* **template:** add Latest Release, License, and Open-in-DevContainer README badges ([#143](https://github.com/evanharmon1/harmon-init/issues/143)) ([b83fd2f](https://github.com/evanharmon1/harmon-init/commit/b83fd2f6e9947ad1da4fc4a0399dd65c8da9c180))


### Bug Fixes

* **template:** harden side-effect tasks, fix buildx input, broaden node_modules ignore ([#142](https://github.com/evanharmon1/harmon-init/issues/142)) ([83bdc0a](https://github.com/evanharmon1/harmon-init/commit/83bdc0acbaf8f8dfd2562a6ff8df5ea2fb40965c))

## [3.8.0](https://github.com/evanharmon1/harmon-init/compare/v3.7.0...v3.8.0) (2026-06-28)


### Features

* **template:** track curated .vscode config, ignore machine-written extras ([#138](https://github.com/evanharmon1/harmon-init/issues/138)) ([edf3499](https://github.com/evanharmon1/harmon-init/commit/edf349972d235e4ace68277e342a67fab073ba2c))

## [3.7.0](https://github.com/evanharmon1/harmon-init/compare/v3.6.0...v3.7.0) (2026-06-28)


### Features

* **template:** track the workspace file and .meta/ instead of ignoring them ([#136](https://github.com/evanharmon1/harmon-init/issues/136)) ([07ff52f](https://github.com/evanharmon1/harmon-init/commit/07ff52f43069f6d89ed8868a19ef369bc9b8eba7))


### Bug Fixes

* **template:** make rendered output Prettier-clean + guard it in test-template ([#133](https://github.com/evanharmon1/harmon-init/issues/133)) ([67a4f36](https://github.com/evanharmon1/harmon-init/commit/67a4f36c701cce60cc1d19cb02db07ca03d807a7))

## [3.6.0](https://github.com/evanharmon1/harmon-init/compare/v3.5.1...v3.6.0) (2026-06-28)


### Features

* **template:** add web-astro quality gates (JSON-LD/OG/responsive/links) + Site Overview ([#132](https://github.com/evanharmon1/harmon-init/issues/132)) ([4052922](https://github.com/evanharmon1/harmon-init/commit/405292229663d43522b2dafd7641da43f52b7409))
* **template:** make `verify` the fast agent gate and `ci` a full CI mirror ([#131](https://github.com/evanharmon1/harmon-init/issues/131)) ([31eb4c0](https://github.com/evanharmon1/harmon-init/commit/31eb4c0a3d1602c709910d37112dc86dff3f481b))


### Bug Fixes

* pin the uv and starship installers in the devcontainer image ([#130](https://github.com/evanharmon1/harmon-init/issues/130)) ([0a99873](https://github.com/evanharmon1/harmon-init/commit/0a9987321c22f502a36a3f8fd9d6e603a7a5cc6d))
* **template:** make editor/prettier config project-type-aware ([#126](https://github.com/evanharmon1/harmon-init/issues/126)) ([53e0e30](https://github.com/evanharmon1/harmon-init/commit/53e0e305f3a0308dfe73125c485170b212c50d4c))
* **template:** make generated CI correct on hosted and self-hosted runners ([#125](https://github.com/evanharmon1/harmon-init/issues/125)) ([5b85fe2](https://github.com/evanharmon1/harmon-init/commit/5b85fe29b2f03969e7bbeafa24a91d3d2f7609ef))


### Performance Improvements

* **template:** drop npm download cache from devcontainer image layers ([#127](https://github.com/evanharmon1/harmon-init/issues/127)) ([0a90a5a](https://github.com/evanharmon1/harmon-init/commit/0a90a5a3c1405f5700ade99c55cc3f090be1d650))

## [3.5.1](https://github.com/evanharmon1/harmon-init/compare/v3.5.0...v3.5.1) (2026-06-27)


### Bug Fixes

* **template:** drop trailing blank line in .copier-answers.yml ([#122](https://github.com/evanharmon1/harmon-init/issues/122)) ([ec98078](https://github.com/evanharmon1/harmon-init/commit/ec980781de641b0d8528e4d153ac908722f94ed6))

## [3.5.0](https://github.com/evanharmon1/harmon-init/compare/v3.4.0...v3.5.0) (2026-06-26)


### Features

* **status:** show CHECKLIST.md completion in status:setup ([#116](https://github.com/evanharmon1/harmon-init/issues/116)) ([5efdb72](https://github.com/evanharmon1/harmon-init/commit/5efdb72df1c9307be929e641217ddefd777027a7))

## [3.4.0](https://github.com/evanharmon1/harmon-init/compare/v3.3.3...v3.4.0) (2026-06-26)


### Features

* **template:** make copier update safe (no target-repo complexity) ([#112](https://github.com/evanharmon1/harmon-init/issues/112)) ([7dd0dfa](https://github.com/evanharmon1/harmon-init/commit/7dd0dfa1221b14719ad8e611ae19885c6a9e9810))

## [3.3.3](https://github.com/evanharmon1/harmon-init/compare/v3.3.2...v3.3.3) (2026-06-25)


### Bug Fixes

* **status:** detect setup workflows by .yml and .yaml ([#109](https://github.com/evanharmon1/harmon-init/issues/109)) ([ba52871](https://github.com/evanharmon1/harmon-init/commit/ba52871e129c6e5e6494a72478f2feb2ca019ad7))

## [3.3.2](https://github.com/evanharmon1/harmon-init/compare/v3.3.1...v3.3.2) (2026-06-25)


### Bug Fixes

* **template:** idempotent task bootstrap + task test:tasks Taskfile guard ([#102](https://github.com/evanharmon1/harmon-init/issues/102)) ([1944d6e](https://github.com/evanharmon1/harmon-init/commit/1944d6e4ac00f494b545e44e067893150ff903db))

## [3.3.1](https://github.com/evanharmon1/harmon-init/compare/v3.3.0...v3.3.1) (2026-06-25)


### Bug Fixes

* **status:** status.sh set -e safety + Brewfile local-tooling parity (tokei, gum, television) ([#100](https://github.com/evanharmon1/harmon-init/issues/100)) ([581a6ec](https://github.com/evanharmon1/harmon-init/commit/581a6ec2bd161647028273604a25009225f89670))

## [3.3.0](https://github.com/evanharmon1/harmon-init/compare/v3.2.1...v3.3.0) (2026-06-24)


### Features

* **status:** add GitHub setup-completeness audit (task status:setup) ([#95](https://github.com/evanharmon1/harmon-init/issues/95)) ([98556aa](https://github.com/evanharmon1/harmon-init/commit/98556aa32b7e835c047865cd581c550d5296a625))
* **status:** broaden setup audit + visual grouped output ([#97](https://github.com/evanharmon1/harmon-init/issues/97)) ([c896ac0](https://github.com/evanharmon1/harmon-init/commit/c896ac0da3da79be0a8cf573ef14458dd97188ed))

## [3.2.1](https://github.com/evanharmon1/harmon-init/compare/v3.2.0...v3.2.1) (2026-06-24)


### Bug Fixes

* **template:** skip private vulnerability reporting on private repos ([#93](https://github.com/evanharmon1/harmon-init/issues/93)) ([8c755e2](https://github.com/evanharmon1/harmon-init/commit/8c755e2f7b43d6637f7cd1aa05b7621c25cce1de))

## [3.2.0](https://github.com/evanharmon1/harmon-init/compare/v3.1.1...v3.2.0) (2026-06-24)


### Features

* **devcontainer:** delegate Claude hooks to Taskfile and add permission tests ([#88](https://github.com/evanharmon1/harmon-init/issues/88)) ([00b4217](https://github.com/evanharmon1/harmon-init/commit/00b4217dcb1cb352525399e1208e7cfe5d44d7f6))
* **template:** add `task setup:github` for idempotent repo settings ([#86](https://github.com/evanharmon1/harmon-init/issues/86)) ([88a0940](https://github.com/evanharmon1/harmon-init/commit/88a0940c6f7337807693341c553f353bbfa30450))
* **template:** add code_owner question and improve issue/PR templates ([#89](https://github.com/evanharmon1/harmon-init/issues/89)) ([af4e742](https://github.com/evanharmon1/harmon-init/commit/af4e742e2bbc5e2fe57b016ece62169b82ec4121))


### Bug Fixes

* **template:** markdownlint — exclude artifact dirs + MD024 siblings_only ([#84](https://github.com/evanharmon1/harmon-init/issues/84)) ([7c7ae07](https://github.com/evanharmon1/harmon-init/commit/7c7ae072b0205ed85f966d94e7438c8b24ef4087))

## [3.1.1](https://github.com/evanharmon1/harmon-init/compare/v3.1.0...v3.1.1) (2026-06-23)


### Bug Fixes

* don't enforce a repo-wide YAML extension convention ([#81](https://github.com/evanharmon1/harmon-init/issues/81)) ([bb5b42d](https://github.com/evanharmon1/harmon-init/commit/bb5b42dc557eb903bb44cf61eb10e32b0cd500b5))
* ensure rendered LICENSE ends with a trailing newline ([#80](https://github.com/evanharmon1/harmon-init/issues/80)) ([42bc585](https://github.com/evanharmon1/harmon-init/commit/42bc585acd141d1fc1ded3b4c69759410fe3c3de))

## [3.1.0](https://github.com/evanharmon1/harmon-init/compare/v3.0.3...v3.1.0) (2026-06-22)


### Features

* authenticate CI workflows as a GitHub App (not a PAT) ([#74](https://github.com/evanharmon1/harmon-init/issues/74)) ([4931dfe](https://github.com/evanharmon1/harmon-init/commit/4931dfe39b5742117c1a41c2eec50692797bb469))
* release-please, DESIGN.md, IaC scaffolds, and CI polish ([#72](https://github.com/evanharmon1/harmon-init/issues/72)) ([b925224](https://github.com/evanharmon1/harmon-init/commit/b925224de9840246bf91459cebe87990d465f090))

## [3.0.0]

Breaking redesign porting the current repo conventions from harmon-infra and
sommerlawn-web into the template.

### Added

- Template generation test harness (`task test:template:*` +
  `scripts/test-template.sh`) with a 4-profile matrix (minimal/web/iac/full)
  run locally, in pre-push hooks, and in CI.
- New copier questions: `github_org`, `project_type`
  (general | web-astro | web-app | iac | docs), `include_terraform`,
  `include_ansible`, `ci_runner` (ubuntu-latest | self-hosted).
- Template: lefthook + commitlint + gitleaks, namespaced Taskfile,
  Claude Code GitHub workflows (plan/implement/review), CodeQL,
  devcontainer prebuild workflow (GHCR), branch-protection ruleset JSON,
  renovate.json, .coderabbit.yaml, dual-profile devcontainer (AI bot +
  human dev with Tailscale) ported from harmon-infra, docs tree
  (architecture/decisions/guides/runbooks/product + README/tests/
  troubleshooting/glossary/roadmap/onboarding/branch-protection/CHECKLIST),
  specs/ and tests/ at root, CHANGELOG.md, .claude settings, conditional
  pyproject.toml/.python-version (uv), terraform/ansible skeletons.
- Canonical `AGENTS.md` with `CLAUDE.md`/`GEMINI.md` symlinks (both layers).

### Changed

- Custom jinja delimiters `[[ ]]` / `[% %]` via `_envops` (no more
  `{% raw %}` escaping); `_preserve_symlinks: true`.
- `devcontainer` defaults to yes; `bunch_add` defaults to no (CI-safe).
- Root layer dogfoods the same conventions (lefthook, gitleaks, namespaced
  Taskfile, renovate, coderabbit).

### Removed

- Auto-release on merge to main (both layers) — releases are now manual via
  `task release:patch|minor|major`.
- pre-commit, whispers, check_for_pattern.sh, justfile/howzit conditionals,
  dependabot.yml (Renovate owns version updates; Dependabot alerts are repo
  settings), legacy questions (`ci_cd`, `git_provider`, `docker_*`,
  `project_url`, `github_collaboration_templates`, ...).
