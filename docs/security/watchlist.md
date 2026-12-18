# MySite security watchlist

Maintained as of 2026-12-18. Scope: the consolidated amd64 Perl 5.44.0
candidate, not the existing v0.1.56 Hive deployment. This is a review
queue, not an ignore list or a guarantee of workload safety. See
[assessment.md](assessment.md) for detailed evidence and assumptions.

## Open advisory monitoring

| Component | Assessed version | Advisory IDs | Current disposition | Review trigger |
|---|---|---|---|---|
| Perl | 5.44.0 | CVE-2026-15534 | Affected; potential exposure reduced by request-size controls, live enforcement and other subject sources not yet fully verified | Stable upstream fix, gateway/backend/access-path or regex/input changes |
| Net::Server | 2.017 | CVE-2026-124290 through CVE-2026-124306 inclusive; CVE-2026-135843 | 18 scoped not_affected decisions | Upstream fix; Starman, server mode, runtime user/groups, protocol or relevant configuration changes |
| IO::Socket::SSL | 2.098 | CVE-2026-129891, CVE-2026-129892 | Scoped not_affected: updater not used and installed module not writable by runtime user | Upstream fix; PSL updater, filesystem or TLS configuration changes |
| Plack | 1.0057 | CVE-2026-7381 | Scoped not_affected: XSendfile middleware not enabled or observed loaded | Upstream fix/removal; middleware or file-serving changes |
| File::Temp | 0.2312 | CVE-2011-4116 | Scoped not_affected: enhanced safety checks not used in observed paths | Upstream fix; safety level, temp paths, multipart processing or runtime identity changes |

All scoped decisions require reassessment if the installed source,
version, or relevant assumptions change. Keep the scanner findings
visible. The earlier Storable CVE-2026-57433 is fixed by bundled 3.41
per upstream version range; keep the version-catalog discrepancy in
the assessment as evidence and verify the effective version on upgrades.

## Temporary core overrides

| Module | Carton version | Advisory |
|---|---|---|
| CPAN::Meta::YAML | 0.021 | CVE-2026-148636 |
| Net::FTP | 3.17 | CVE-2026-40558 |
| Pod::Text | v6.1.1 | CVE-2026-82560 |

Review on every Perl base upgrade. Remove each explicit constraint only
after the bundled version is confirmed fixed, the dependency lock is
updated deliberately, and effective-version and regression checks pass.
Shadowed bundled copies may still be reported by filesystem scans.

## Baseline and review rules

The [2026-12-18 validation run](https://github.com/peter-kaagman/MySite/actions/runs/50291735173)
compared the consolidated candidate with the immutable v0.1.56 reference
using the same Trivy database: 242 findings, 117 unique IDs, 0 Critical,
57 High, 87 Medium, 82 Low, 16 Unknown; zero newly introduced package/ID
pairs. The remaining OS findings have not all been individually assessed.
CPAN snapshot/local/interpreter audit totals were 24/24/8 (overlapping,
not additive); reconcile scanner/version-range inconsistencies when found.

For ongoing maintenance:

- Scan the deployed image and new candidates, retaining image digest,
  scanner/database version, package versions, advisory IDs, severity,
  fixed version and dated evidence. Do not equate image changes with
  database changes.
- Review new findings, changed severity or affected ranges, available
  fixes, changed package versions and changed workload assumptions.
- Prioritize newly introduced, reachable and higher-severity findings.
  Keep unresolved findings visible even if no fix is available.
- Re-run relevant regression and runtime inspections after changes.
- Confirm the deployed image and its actual configuration match the
  assessed assumptions after rollout; in particular verify gateway
  policy and backend access for the remaining Perl advisory.
- Review and refresh this list after every release and material security
  assessment. The maintainers decide remediation and risk acceptance.

This is a human-maintained watchlist. Automatic comparison and optional
AI-assisted interpretation are follow-up work; no Hive/Ollama integration
is implemented by this file. AI should summarize and interpret evidence,
not replace deterministic detection, validation or maintainer decisions.
