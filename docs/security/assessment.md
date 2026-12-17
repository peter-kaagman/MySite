# Workload vulnerability assessment

This document records applicability decisions for MySite, not a scanner suppression
list. A dependency can contain vulnerable functions without those functions being
reachable in the assessed workload. A `not_affected` decision does not mean the
upstream vulnerability has been fixed. Keep the underlying findings visible.

## Net::Server 2.017 — assessed 2026-12-17

**Scope:** MySite container candidate (not the currently deployed v0.1.56), Linux
amd64, Starman 0.4019, Net::Server 2.017, Dancer2 2.3.1, the round-two Carton
snapshot and the non-root production startup command. Assessment also assumes
the reviewed deployment has no command, environment or user overrides that enable
the vulnerable server modes. The test did not inspect a live Kubernetes pod.

**Decision:** 18/18 reported advisories are `not_affected` for this candidate and
configuration. The vulnerable code is still in the dependency; no fixed version
was reported by the audited database. This is a scoped, evidence-based assessment,
not an assertion that Net::Server or MySite is generally vulnerability-free.

### Evidence

- [Round-two dependency resolution, audit and regression tests](https://github.com/peter-kaagman/MySite/actions/runs/50145280879):
  Net::Server 2.017, 18 advisories; CPAN::Audit 20261212.001, CPANSA::DB 20261214.001.
- [Runtime inspection and regression tests](https://github.com/peter-kaagman/MySite/actions/runs/50148789172),
  commit `8efe024d8b04684ee47c37bcfc0950626f779b37`: successful rebuild from the tested
  dependency manifests and base-image digests; 122/122 regression assertions passed.
  The inspection recorded successful request completion in all five worker processes.
- [CPAN Security Group's original 18-CVE disclosure, 2026-11-30](https://www.openwall.com/lists/oss-security/2026/11/30/1).
- [Starman 0.4019 Server.pm](https://github.com/miyagawa/Starman/blob/0.4019/lib/Starman/Server.pm):
  inheritance from Net::Server::PreFork; own `process_request` and `_read_headers`
  (including `sysread` with EOF handling); TCP default and Linux serialization options.
- [Starman 0.4019 Plack handler](https://github.com/miyagawa/Starman/blob/0.4019/lib/Plack/Handler/Starman.pm):
  server startup and optional Net::Server configuration arguments.
- Net::Server 2.017 source: [Server.pm](https://github.com/rhandom/perl-net-server/blob/2.017/lib/Net/Server.pm)
  (privilege drop, chroot, allow/deny and request dispatch),
  [PreFork.pm](https://github.com/rhandom/perl-net-server/blob/2.017/lib/Net/Server/PreFork.pm)
  (conditional flock), [Proto/TCP.pm](https://github.com/rhandom/perl-net-server/blob/2.017/lib/Net/Server/Proto/TCP.pm)
  (the separate vulnerable read helper).
- MySite `Dockerfile_MySite_clean` and `bin/app.psgi` reviewed at the inspection
  commit. Startup is `plackup -s Starman -p 5000 -E production bin/app.psgi`;
  image user is `dancer` (UID 1000). The reviewed deployment uses an HTTP backend
  behind a TLS-terminating gateway.

Observed runtime evidence, before binding and during representative application
requests (test-only read-only instrumentation, not shipped in the image):

| ID | Observation |
|---|---|
| E1 | UID/EUID 1000, GID/EGID and supplementary groups 1000 at startup; no root group before or after bind. |
| E2 | Starman inherits Net::Server::PreFork; request handler and header reader belong to Starman::Server. |
| E3 | Listener protocol TCP; no SSL arguments or custom Net::Server arguments. |
| E4 | No application-level chroot; no allow, deny, cidr_allow or cidr_deny rules. |
| E5 | `serialize=none`, `lock_file=unset`. |
| E6 | Net::Server::HTTP, ::PSGI, ::Thread, ::Proto::SSL and ::Proto::SSLEAY absent from loaded-module inventory at pre-loop and after the first completed request in each of five workers. |
| E7 | Tagged Starman source uses its own bounded header reading and checks EOF; the Net::Server TCP `read_until` helper is not used by that HTTP path. |
| E8 | 122 regression assertions passed; runtime instrumentation did not send exploit payloads. |

### Individual decisions

Severity is as reported by CPAN::Audit, not an independent MySite risk score.
Every row is a conditional `not_affected` decision (no vulnerable execution path
or required configuration in the assessed workload).

| CVE | Scanner severity | Required vulnerable feature | Decision rationale / evidence | Status |
|---|---|---|---|---|
| CVE-2026-124290 | Medium | Net::Server `read_until` loop on disconnected client | Starman owns HTTP header and body handling, uses its own reads with EOF checks rather than the affected helper. E2, E7. | not_affected |
| CVE-2026-124291 | Medium | Net::Server::Proto::SSL handshake | Plain TCP listener; affected server-side TLS implementation not loaded. E3, E6. | not_affected |
| CVE-2026-124292 | High | Root startup with file ownership change | Server starts non-root; affected root-to-user startup prerequisite absent. E1. | not_affected |
| CVE-2026-124293 | Medium | Net::Server::Thread connection handling | PreFork, not Thread. E2, E6. | not_affected |
| CVE-2026-124294 | Critical | Net::Server allow regex with alternation | No allow/deny regex or CIDR rules configured in Net::Server. E4. | not_affected |
| CVE-2026-124295 | High | Net::Server::PSGI request exception handling | Starman owns request processing; affected PSGI server implementation not loaded. E2, E6. | not_affected |
| CVE-2026-124296 | Critical | Net::Server::HTTP CGI body forwarding | Net::Server::HTTP not loaded; Dancer2 PSGI app served via Starman, not its CGI dispatch. E2, E6. | not_affected |
| CVE-2026-124297 | High | Net::Server::Proto::SSLEAY client certificate options | No SSLEAY server-side listener or implementation in use. E3, E6. | not_affected |
| CVE-2026-124298 | High | Root startup and incomplete group privilege drop | Server and groups already unprivileged from startup. E1. | not_affected |
| CVE-2026-124299 | Critical | Net::Server application-level chroot | Chroot option not set. Container isolation is not this chroot feature. E4. | not_affected |
| CVE-2026-124300 | Medium | Thread server request alarm | PreFork, not Thread; affected Thread implementation not loaded. E2, E6. | not_affected |
| CVE-2026-124301 | High | Net::Server::HTTP trusted Perl script dispatch | Affected HTTP implementation not loaded; Starman serves the Dancer2 app. E2, E6. | not_affected |
| CVE-2026-124302 | Medium | SSLEAY double close of streaming writer | Affected SSLEAY and Net::Server::PSGI implementations not loaded. E3, E6. | not_affected |
| CVE-2026-124303 | High | Net::Server::Proto::SSLEAY connection error handling | No SSLEAY listener or loaded implementation. E3, E6. | not_affected |
| CVE-2026-124304 | High | Net::Server::Proto::SSLEAY EOF handling | No SSLEAY listener or loaded implementation. E3, E6. | not_affected |
| CVE-2026-124305 | Medium | PreFork shared flock lock file | Flock accept serialization disabled and lock file unset. E5. | not_affected |
| CVE-2026-124306 | Critical | Net::Server::HTTP path-prefix dispatch | Starman/Dancer2 dispatch; affected Net::Server::HTTP code not loaded. E2, E6. | not_affected |
| CVE-2026-135843 | Critical | Net::Server::PSGI blocked response writer | Starman uses its own response implementation; affected PSGI server implementation absent from loaded modules. E2, E6. | not_affected |

These decisions concern the specified CVEs only. They do not establish that
Starman has no equivalent or independent denial-of-service, parsing, TLS or
access-control problems. Loaded-module observation is representative, not
exhaustive coverage of all possible future requests. No exploitability tests were
performed against the live workload.

### Reproducibility

SHA-256 of assessed inputs and loaded source files (retained in inspection logs):

| Item | SHA-256 |
|---|---|
| cpanfile | `72fed2ad5e0b4d62db1ab3beaf68bbfbf0e88937d47ba3a6075cc033f03995fd` |
| cpanfile.snapshot | `0c92b327391ab8a82490f097c85944b804f74d23cee080b10ab87ea6270249d5` |
| Starman/Server.pm | `b85db40199ca4cc8166de419674e9a85365897ac2e264a77fc4b850c7a18a4a0` |
| Net/Server.pm | `43a873ead47be09e079934a3129160ca6c13dad04f03922b3b09f931085e3a64` |
| Net/Server/PreFork.pm | `bde2dd47f0eff3471ad6a643c3a3715212e1ed15c623f7398119e75dbc3551fd` |
| Net/Server/Proto/TCP.pm | `11a9afadeab93b64b71aa208a13459b59b48a7304a1fb5f2060d503c558d9002` |

### Maintenance and re-evaluation

- Do not fork or patch Net::Server solely to remove these findings; follow
  upstream releases and advisories.
- Re-evaluate upon changes to Starman, Net::Server, the lockfile or relevant
  application code, the startup command, effective identity/group membership,
  server configuration/modes, gateway TLS or backend protocol, or CVE scope.
- Before applying the decisions to a release, verify the release uses the
  assessed snapshot and relevant runtime configuration; repeat the runtime checks
  for the final candidate and verify the actual workload configuration after
  deployment.
- Keep this assessment in Git; do not automatically suppress scanner results.
  Store any future VEX statements with precise affected product/version scope
  and supporting evidence. If assumptions change, revert the corresponding
  decision to `under_investigation` until reviewed.
