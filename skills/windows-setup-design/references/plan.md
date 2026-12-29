# Proven workflow and reusable implementation plan

Use this workflow against the actual product and environment. Keep package behavior separate from application behavior. Verify the real installed state, approved prerequisites, service/port ownership, exact package content, recoverable transactions and genuine commissioning rather than relying on a successful installer exit alone.

## Reusable sequence
1. **Scope and appearance.** Identify supported modes/roles/platforms, install and data ownership, existing product/source, maintenance decisions, prerequisites, and choose one visual concept. Define acceptance before editing.
2. **Preflight.** Validate actual installation registration, package signatures/digests and available disk; derive minimum prerequisite compatibility from the actual product, independently verify provider/OS/architecture and media integrity; detect current running service/port/version and stop if ambiguous. Report actionable errors before elevation/mutation. Detect occupied ports before Install and recheck immediately before use.
3. **Package.** Inventory only required binaries/resources/licenses, version and sign as applicable; avoid embedding third-party installers when user chooses online prerequisite. Generate deterministic role manifest and digests from final files; record compression/package-size tradeoff and distinguish launcher size from complete distribution. Keep all dependencies in the selected deliverable (or an explicitly online bootstrapper).
4. **Fresh.** Install once for an authorized clean target. Download needed prerequisite via verified HTTPS, validate exact bytes and signature before execution, handle offline/cancel/corrupt media, run unattended using a private option file where supported, verify exit/readiness and clean temporary media. No password in logs/arguments. Publish only owned app files/services/shortcuts after verified stages. Set up Master in product UI, not a duplicated installer account form. Verify genuine commissioning and endpoint health.
5. **Resume and maintenance.** Persist clear recoverable stage/status. Match generation, role, current/pending identity and old/new hashes. Resume only the exact incomplete generation; no fresh retry. For Update/Repair, close app windows safely, snapshot necessary rollback metadata, verify prior images, stage replacements and atomically publish; verify new installed hashes and rollback on a failed step. Preserve data/accounts and prior backup files. Updates use committed locations; no further DB location prompts. Keep Data uninstall is separate; never delete external DB or its data as collateral.
6. **Verify on actual Windows, with an approved test target.** Source/fixture tests first, then clean and existing-service scenarios, occupied port, network loss, no internet, cancel/restart at each stage, compatible and unsupported prerequisite, wrong version/pin/role, failed swap and rollback, Resume and repeated Update, normal launch and actual service/endpoint commissioning, shortcuts and OS Apps registration. Test app login/roles/business API separately; do not operate on live credentials, device policies, or customer data. Validate target OS versions on real hosts/VMs before claiming support.
7. **UI acceptance.** Compare 100/125/150/200% scaling, 720p/short work areas, Arabic RTL and English, keyboard, tab order and text contrast; compact dialogs have safe close and always-accessible buttons, scroll content instead of clipping. Full workspaces may resize to fill viewport. Readable stage-based progress and verified completion; capture actual screenshot. Review selected visual style before full build. Use consistent neutral background and product accent.
8. **Delivery.** State exact source revision/package path/hash, full distributable size, actual test outcomes and gaps; give user safe install/update path. Keep plans and artifacts scoped; update this reference from real failures, not theory.

## Minimum release checks
| Case | Expected |
| --- | --- |
| No DB, DB needed | verified download, successful official install and ready independent service |
| Compatible installed running DB | no download; reused same service/port |
| Stopped, ambiguous or too-old DB | clear safe decision; no arbitrary upgrade or cleanup |
| Client/Manager endpoint only | no DB setup |
| Preferred port busy | choose/confirm free alternative before mutation; recheck |
| Interrupted/pending Fresh | explicit matching Resume or hold; no fake success |
| App-only upgrade twice | same DB/account/pairing, backups retained, exact target file hashes |
| Failed update | rollback verified, no data loss |
| App/API failure after Setup | diagnose app separately; no database reset |
| Compact screen + validation error | visible navigation and action buttons, usable localized text |

For current official guidance and sample installer designs use the theme catalog. Verify external prerequisite releases/support at the time of a real task rather than hardcoding a dated version matrix into unrelated installers.
