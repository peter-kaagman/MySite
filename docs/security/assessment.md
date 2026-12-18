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

## IO::Socket::SSL 2.098 — assessed 2026-12-17

**Scope:** same round-two candidate and snapshot hashes as the Net::Server
assessment above; Linux amd64, UID/GID 1000, IO::Socket::SSL 2.098. MySite uses
outbound HTTPS through LWP::UserAgent for OAuth token and userinfo requests.
Inbound TLS termination at the gateway is not the reason for this decision.

**Decision:** both reported advisories are `not_affected` for the assessed
candidate and configuration. The vulnerable function is present, but updating
the installed Public Suffix List is not part of the application request path,
and the updater's own file-write prerequisite is not met.

### Evidence

- [CPAN Security Group's disclosure](https://www.openwall.com/lists/oss-security/2026/11/17/33);
  both CVEs concern `IO::Socket::SSL::PublicSuffix::update_self_from_url`.
  No fixed distribution version was reported in our round-two audit; an
  upstream patch exists.
- [IO::Socket::SSL 2.098 source, PublicSuffix.pm](https://github.com/noxxi/p5-io-socket-ssl/blob/2.098/lib/IO/Socket/SSL/PublicSuffix.pm):
  the updater explicitly rejects an unwritable module file before fetching
  a list; normal `default` initialization reads the built-in data instead.
  [SSL.pm](https://github.com/noxxi/p5-io-socket-ssl/blob/2.098/lib/IO/Socket/SSL.pm)
  uses the default public suffix data in hostname verification.
- MySite `lib/MySite/User.pm` uses LWP::UserAgent for OAuth; `config.yml`
  defines HTTPS provider endpoints. The reviewed production configuration
  does not invoke the updater.
- [Runtime inspection](https://github.com/peter-kaagman/MySite/actions/runs/50173706736)
  at commit `3e21a92724d3d81ccfd323cb3856e9bcf0aea2b4`: passed. Rebuilt
  the round-two snapshot with the same base digests; manifest hashes match
  the preceding assessment.

| ID | Runtime evidence |
|---|---|
| S1 | UID/GID 1000, no root group, installed IO::Socket::SSL 2.098. |
| S2 | Loaded `/app/local/lib/perl5/IO/Socket/SSL/PublicSuffix.pm`: owner 0, group 0, mode 0444, effective writable check false. |
| S3 | No literal updater reference in the application lib/bin/config/environment files. Search of the installed local dependency tree and executables found only the PublicSuffix module itself. |
| S4 | Built-in suffix lookup for a known domain succeeded without a network connection. |
| S5 | An isolated LWP HTTPS request using a fixture certificate and explicit trust succeeded for its correct hostname, while the wrong hostname was rejected explicitly by hostname verification. A test-only guard would fail if the updater was invoked during these requests. |

PublicSuffix.pm SHA-256:
`2ebb05d1aa15648f93e4f52f0a6a8a8e2a7d453be4b772b6194ef6d2125536a9`.

### Individual decisions

| CVE | Scanner severity | Required vulnerable feature | Decision rationale / evidence | Status |
|---|---|---|---|---|
| CVE-2026-129891 | High | Updater fetching and persisting an attacker-influenced public suffix list | No updater call in the reviewed application path; built-in list used; updater cannot write its installed source as runtime user. S1–S5. | not_affected |
| CVE-2026-129892 | Critical | Updater rewriting its Perl module with untrusted list content | Same absent updater path and unsatisfied file-write prerequisite. S1–S5. | not_affected |

These decisions do not claim that all certificate-validation or OAuth flows
are secure. The TLS fixture did not contact Google/GitHub, use real credentials,
or execute the vulnerable updater. The inspection ran in a disposable candidate,
not the live pod; the source-reference search does not prove that dynamic
invocation is impossible. The permissions check applies to the actual installed
file, not to an arbitrary attacker with pre-existing filesystem control.

### Maintenance and re-evaluation

Reconsider if the snapshot or module source changes, the runtime identity or
filesystem permissions change, any startup/maintenance/build script starts
refreshing the PSL via the updater, or TLS/client configuration changes.
Verify the final released candidate and deployed workload match the assessed
assumptions. Follow upstream releases for a permanent fix; do not suppress
the original scanner findings automatically.

## Plack 1.0057 — assessed 2026-12-18

**Scope:** same round-two candidate and dependency manifest hashes as above,
Linux amd64, Plack 1.0057, Starman 0.4019, Dancer2 2.3.1. This is not a
live-pod assessment.

**Decision:** CVE-2026-115825 is fixed by the upgrade to Plack 1.0057
(fixed range starts at 1.0056 in the audit database). The remaining
CVE-2026-7381 is `not_affected` in the assessed application configuration.
The deprecated XSendfile middleware is still installed in the candidate;
this decision does not claim that its insecure design has been fixed.

### Evidence

- [Plack 1.0057 XSendfile documentation](https://metacpan.org/release/MIYAGAWA/Plack-1.0057/view/lib/Plack/Middleware/XSendfile.pm)
  describes deprecation due to unsafe configuration through request headers.
- [CVE-2026-7381](https://security-tracker.debian.org/tracker/CVE-2026-7381).
  The vulnerable behavior requires the middleware to participate in processing
  a file response. Its `call` method reads the variation and path-mapping
  configuration from the PSGI environment.
- [Tagged Plack source](https://github.com/plack/Plack/blob/1.0057/lib/Plack/Middleware/XSendfile.pm)
  confirms the implementation still exists in that release.
- [Round-two audit](https://github.com/peter-kaagman/MySite/actions/runs/50145280879):
  one residual Plack advisory after the upgrade, compared with two originally.
- [Runtime inspection](https://github.com/peter-kaagman/MySite/actions/runs/50254075205),
  commit `f5f15793dc3b871a4e1dcd8ed806bcdcfe3dd69a`, passed. The manifest hashes
  match the preceding assessments.

| ID | Evidence |
|---|---|
| P1 | Plack 1.0057; XSendfile module file present at `/app/local/lib/perl5/Plack/Middleware/XSendfile.pm`. |
| P2 | No literal XSendfile, X-Sendfile or X-Accel-Redirect/Mapping references in the installed application lib/bin/config/environment files. The PSGI entrypoint serves MySite directly. |
| P3 | XSendfile absent from the Perl loaded-module inventory at server pre-loop and after all 38 observed completed request hooks. Test-only instrumentation failed on any detected load. |
| P4 | 122/122 regression assertions passed, including functional assertion 64: uploaded image served. |

Installed XSendfile.pm SHA-256:
`e829d3b23be5ce806b8daa8bb0486a0c6d470d4896f9ed8f180390bb6dc7d0ea`.

### Individual decisions

| CVE | Decision rationale | Status |
|---|---|---|
| CVE-2026-115825 | Plack upgraded to 1.0057; the audit reports the fix from 1.0056 onward. | fixed |
| CVE-2026-7381 | The vulnerable middleware is installed but not enabled by the reviewed application and not loaded in representative runtime requests, including static file delivery. P1–P4. | not_affected |

The latter conclusion is based on the absence of the vulnerable execution
path, not on assumed header filtering by the reverse proxy. Runtime
observations are representative, not exhaustive; no exploit payloads were
sent and no live gateway or pod was tested.

### Maintenance and re-evaluation

Reconsider if Plack, Dancer2, the startup configuration, middleware stack,
file-serving implementation, dependency snapshot, or the advisory scope
changes. Verify the final release and workload configuration before applying
this decision in production. Follow upstream removal/fixes; do not enable
the deprecated middleware or suppress its scanner findings automatically.

## Perl 5.44 experiment — optional HTTP XS accelerators (2026-12-18)

**Decision:** remove `HTTP::XSCookies` and `HTTP::XSHeaders` from the
proposed production dependency manifests, including the optional
`accelerate` feature. Retain the tested Perl 5.44.0 candidate for further
assessment. The live Hive deployment and release tags are unchanged.

This is a dependency and maintenance decision, not a finding that either
module is inherently insecure or universally unnecessary.

### Evidence

| Experiment | Observation |
|---|---|
| [Original locked upgrade](https://github.com/peter-kaagman/MySite/actions/runs/50255827662) | The Perl 5.40 reference built; the Perl 5.44 candidate failed while building HTTP::XSCookies 0.000021 and HTTP::XSHeaders 0.400005. |
| [Expanded build diagnostics](https://github.com/peter-kaagman/MySite/actions/runs/50258361170) | Both locked releases forced C89; Perl 5.44 headers use newer C syntax. |
| [Perl 5.44 without either accelerator](https://github.com/peter-kaagman/MySite/actions/runs/50259424936) | Both modules confirmed absent; all 122 regression assertions passed. The harmless regex example returned the expected results on 5.44.0. |
| [Updated XSHeaders experiment](https://github.com/peter-kaagman/MySite/actions/runs/50266121230) | HTTP::XSHeaders 1.000100 added as the sole snapshot entry; no other lock entries changed. All 122 normal and 122 instrumented regression assertions passed. Positive control recorded real XS calls. In the instrumented fixture server no module loads, startup calls or request-phase calls were recorded. |

The updated [XSHeaders release metadata](https://metacpan.org/release/XSAWYERX/HTTP-XSHeaders-1.000100/source/META.json)
identifies version 1.000100 as stable; its
[Makefile.PL](https://metacpan.org/release/XSAWYERX/HTTP-XSHeaders-1.000100/source/Makefile.PL)
uses C99. Changelog/POD version text differs from the published package
version. [HTTP-XSCookies 0.000021](https://metacpan.org/dist/HTTP-XSCookies)
was published in March 2018.

### Candidate provenance and limits

Use the `after/` manifests from artifact `mysite-perl-no-http-xs` in
run 50259424936 (artifact ID 17210551023), not the XSHeaders experiment's
manifests. Tested file digests:

| File | SHA-256 |
|---|---|
| cpanfile | `dcd9d4133dd4f7879bf08afb5259cb3e4c573b9643aaab0805f3576fe943c760` |
| cpanfile.snapshot | `f2a5e287814634feafac4ee626f317ca6039636ca36db3c40906f4e6dae70194` |

The call probe observed representative server requests, not every possible
application path. Its separate positive control demonstrates that known XS
calls can be detected; zero observed calls is not a proof of universal
non-use. No performance benchmark was performed. The successful no-XS
candidate supplies independent functional evidence for removal, including
the tested session and authentication paths.

Re-run regression, inventory and security assessments on the consolidated
release candidate before publishing, and revisit accelerators only if a
measured application requirement justifies them. Earlier runtime advisory
assessments on Perl 5.40.5 must be revalidated for the final candidate.

## Perl 5.40 vs 5.44 security comparison (2026-12-18)

[Comparison run 50268107889](https://github.com/peter-kaagman/MySite/actions/runs/50268107889)
passed both complete 122-assertion regression suites. Both images used the
same tested no-HTTP-XS manifests (digests above), identical final Debian
base digest and application sources; the upstream Perl builder/runtime
bases differed. Builds are newly created, so transitive OS package changes
remain possible even with the pinned base. No registry image was published.

Evidence artifact: `mysite-perl-runtime-security`, ID 17214181915.
Trivy 0.69.3, database updated 2026-12-18 07:06:25 UTC; CPAN::Audit
20261212.001, CPANSA::DB 20261214.001.

| Metric | Perl 5.40.5 | Perl 5.44.0 |
|---|---:|---:|
| Image bytes | 143738972 | 144095612 |
| Debian packages | 102 | 102 |
| Trivy findings | 257 | 257 |
| Unique vulnerability IDs | 132 | 132 |
| Critical / high | 0 / 58 | 0 / 58 |
| Medium / low / unknown | 89 / 94 / 16 | 89 / 94 / 16 |
| CPAN snapshot advisories | 31 | 31 |
| Installed local Perl tree advisories | 30 | 30 |
| Installed interpreter library tree advisories | 11 | 11 |
| Exact interpreter version advisories | 2 | 1 |

No Trivy package/ID pairs were added or removed. The CPAN audit scopes
overlap and must not be added together. Counts are scanner evidence,
not a workload exploitability determination.

Targeted queries from effective module versions:

| Component | 5.40.5 version | 5.44.0 version | Advisories reference / candidate |
|---|---|---|---:|
| CPAN::Meta::YAML | 0.018 | 0.020 | 1 / 1 |
| File::Temp | 0.2311 | 0.2312 | 1 / 1 |
| Storable | 3.32_01 | 3.41 | 0 / 0 |
| Net::FTP | 3.15 | 3.15 | 1 / 1 |
| Pod::Text | 5.01_02 | v6.0.2 | 1 / 1 |
| Date::Parse / Time::Zone | see targeted inventory | see targeted inventory | 0 / 0 |

The exact interpreter query no longer reports CVE-2026-19487 on 5.44.0;
the harmless correctness test in run 50259424936 also demonstrated
correct results on the new interpreter. CVE-2026-15534 remains reported.
Storable's targeted query did not report the previously reviewed advisory
on either version, despite the old scanner evidence; reconcile source
and version-range information before marking that item resolved.
Other core advisory applicability and earlier runtime assessments must
still be evaluated for the final candidate. No performance benchmark
was conducted in this comparison.

## Perl 5.44 core module security overrides (2026-12-18)

**Decision:** retain the three explicit Carton overrides in the proposed
consolidated candidate. This decision applies to the tested candidate,
not the existing Hive deployment.

[Core upgrade run 50271086433](https://github.com/peter-kaagman/MySite/actions/runs/50271086433)
at commit `5dac15625e2ca261b5defc998cf64ee08eea91b4` passed.
Evidence artifact: `mysite-perl-core-upgrades`, ID 17214104620.
The input was the verified no-HTTP-XS manifests and pinned Perl 5.44.0
bases from run 50259424936. Only the three intended distribution blocks
were added/replaced; other changes proposed by the resolver were excluded.
The locked deployment build succeeded and all 122 regression assertions
passed. Neither optional HTTP XS accelerator was installed.

| Distribution / module | Bundled version | Effective version | Advisory | Exact-version audit |
|---|---|---|---|---|
| CPAN-Meta-YAML / CPAN::Meta::YAML | 0.020 | 0.021 | CVE-2026-148636 | absent (0 total) |
| libnet / Net::FTP | 3.15 | 3.17 | CVE-2026-40558 | absent (0 total) |
| podlators / Pod::Text | v6.0.2 | v6.1.1 | CVE-2026-82560 | absent (0 total) |

All three modules were actually loaded in a network-isolated Perl
process, at their expected versions, from `/app/local/lib/perl5/`.
This proves effective module precedence under the tested runtime
environment, not that MySite normally invokes all three modules.
The locked snapshot audit decreased from 31 to 28 advisories using
the same CPAN::Audit 20261212.001 and CPANSA::DB 20261214.001 versions.
The underlying bundled copies remain present in the interpreter tree;
filesystem scanner findings for those copies must not be automatically
suppressed. No new Trivy count or live-workload claim is made here.

### Maintenance and re-evaluation

Use the `after/` manifests from this artifact as the proposed consolidated
inputs. Revalidate their content, the effective module versions and
paths, regression coverage, and the previous runtime-specific advisory
decisions in the final build. Review each override on every Perl base
upgrade: if the new upstream Perl bundles a fixed equal or newer version,
remove the explicit override after testing the new effective version
and rerunning the audit. Do not retain old pins indefinitely or replace
the interpreter's bundled files in place. File::Temp and the remaining
interpreter advisory, and the conflicting Storable audit evidence, still
require separate assessment.

## File::Temp 0.2312 — assessed 2026-12-18

**Decision:** CVE-2011-4116 is `not_affected` for the tested candidate's
observed execution paths and default safety-level configuration, subject
to final-candidate and deployed-configuration revalidation. File::Temp
itself is required by the observed multipart request processing and
must not be removed. This is not a fix to File::Temp.

- [Debian security tracker](https://security-tracker.debian.org/tracker/CVE-2011-4116)
  and [Red Hat advisory](https://access.redhat.com/security/cve/cve-2011-4116)
  identify the affected function as `_is_safe`, with incorrect symlink
  handling. The
  [upstream issue](https://github.com/Perl-Toolchain-Gang/File-Temp/issues/14)
  is linked by Debian; no fixed version was available in the reviewed
  audit.
- [Runtime inspection run 50273866333](https://github.com/peter-kaagman/MySite/actions/runs/50273866333),
  commit `cbd2fddebe5ed7509a17dbdbbd0fd25f4815f45d`, passed. Evidence
  artifact `mysite-file-temp-runtime`, ID 17217006811.
- The server used the preceding core-upgrade candidate lock and pinned
  bases. The instrumented server passed all 122 regression assertions.
  The debugger's separate positive control observed both tempfile calls
  and `_is_safe` after selecting MEDIUM in its disposable test process.

| Observation | Result |
|---|---|
| Installed module | File::Temp 0.2312, /usr/local/lib/perl5/5.44.0/File/Temp.pm |
| UID/GID (effective and real) | 1000/1000 |
| Default safe level | STANDARD (0) |
| Default temporary directory | /tmp, owner/group 0/0, mode 1777 |
| Startup File::Temp subroutine calls | 27 |
| Request-phase File::Temp subroutine calls | 42 |
| tempfile calls (HTTP::MultiPartParser) | 2 |
| tempdir calls (HTTP::Entity::Parser::MultiPart) | 2 |
| safe_level getter calls | 8 |
| safe_level setter calls | 0 |
| _is_safe / _is_verysafe calls | 0 |

Source inspection identified the safety checks in the installed module;
the normal STANDARD level does not invoke those enhanced checks during
temporary file creation. The absence of observed calls is not an argument
for removing ordinary temporary-file handling or a guarantee against
other temporary-file vulnerabilities. The probe did not inject exploit
payloads, and representative requests do not establish exhaustive
reachability. Directory ownership/mode alone does not establish safety
against arbitrary local adversaries.

### Reproducibility

| Item | SHA-256 |
|---|---|
| cpanfile | `da5d476aaa40a060795599fc28dc47c04823962552b958a507871466f7a02e13` |
| cpanfile.snapshot | `3f3ddfb71e4526f8daf3ef7682f6454d19163da54f8c509eea529036312296f5` |
| File/Temp.pm | `4de2c2ca6b92324451e0a334a2f7e25ed36e38b3b9305e355870b85d047b1b29` |

### Maintenance and re-evaluation

Reconsider on Perl, File::Temp, multipart parser, application/upload
handling, safety-level configuration, runtime identity, temporary
directory/mount or advisory scope changes. Retain the finding, follow
upstream, and do not weaken safety checks to avoid the reported advisory.
Re-run inspection for the final candidate and verify workload configuration
before applying this decision to production. No live pod was inspected.

## Perl 5.44.0 — remaining interpreter advisory (2026-12-18)

**Status:** `affected` (interpreter); workload exposure reduced by existing
request-size controls, pending live configuration verification and review
of derived/accumulated input. Do not mark as fixed or suppress this finding.
Retain the stable Perl 5.44 candidate; track an upstream stable fix.

[CVE-2026-15534, CPAN Security Group](https://lists.security.metacpan.org/cve-announce/msg/42536248/)
describes an integer overflow in the regex engine's superlinear cache,
leading to out-of-bounds heap access under specific pattern and large
subject conditions. [Red Hat](https://access.redhat.com/security/cve/cve-2026-15534)
rates it Moderate (CVSS 5.7). The published example's subject size is
not a universal safe threshold. The cache's participating-node count
also influences the required size. The exact interpreter audit in run
50268107889 reports the advisory on 5.44.0.

### Existing mitigation evidence (desired state, not observed live)

Hive main, inspected 2026-12-18:

- [ClientSettingsPolicy](https://github.com/peter-kaagman/hive/blob/main/workloads/mysite/client-settings.yaml):
  targets HTTPRoute mysite, `body.maxSize: 10m` (10 MiB).
  [NGINX Gateway Fabric API reference](https://docs.f5.com/nginx-gateway-fabric/2/reference/api/)
  specifies 413 for bodies exceeding this maximum.
- [HTTPRoute](https://github.com/peter-kaagman/hive/blob/main/workloads/mysite/route.yaml):
  mysite.prjv.nl, backend mysite-service:5000.
- [Service](https://github.com/peter-kaagman/hive/blob/main/workloads/mysite/service.yaml):
  ClusterIP, not a direct public LoadBalancer.
- MySite `config.yml` sets image upload max_size to 4194304 bytes
  (4 MiB); ImageUpload.pm validates size in the application after parsing.
  This is not a replacement for the gateway limit.

The reviewed Article.pm consumes HTTP JSON bodies, and Utils.pm also
runs Perl substitutions over Pandoc-produced HTML. A bound on a single
HTTP body is not a proven bound on all regex subjects: persisted text,
expanded/generated HTML, aggregation, outbound responses and traffic
direct to the ClusterIP are separate considerations. No malicious input
or live traffic was generated, and no comprehensive subject-size bound
or regex reachability proof was attempted.

### Follow-up

- Confirm the ClientSettingsPolicy is Accepted, HTTPRoute accepted and
  resolved, and the intended body limit effective (for example inspect
  generated NGINX configuration or verify a harmless over-limit request
  in an isolated environment). Verify access paths to the backend;
  ClusterIP alone does not enforce a network policy.
- Keep the 10 MiB boundary, review other sources of large strings if
  adding ingestion/import/render functionality, and reassess on policy,
  route, regex engine or application changes.
- Follow stable Perl maintenance releases; do not adopt an odd-numbered
  development release or maintain a custom patched interpreter merely
  to remove the scanner finding. Re-test and audit the new stable
  interpreter when a fix is available. The current review did not
  identify an available fixed 5.44 maintenance release.

No changes to Hive, the MySite application, or the container were
made by this review. A deployment decision requires acceptance of this
residual risk and verification of the stated mitigation.

## Storable — advisory reconciliation (2026-12-18)

**Decision:** CVE-2026-57433 is fixed by the bundled Storable 3.41 in
the proposed Perl 5.44.0 candidate, according to the upstream version
range. No additional Carton override is needed. Verify effective
Storable/XS loading in the consolidated image. This decision does not
apply to the unchanged production image or assert that all
deserialization of untrusted data is safe.

[CPAN Security Group's disclosure](https://lists.security.metacpan.org/cve-announce/msg/41780100/)
identifies versions before 3.41 as affected and recommends 3.41 or later.
[Reconciliation run 50287496996](https://github.com/peter-kaagman/MySite/actions/runs/50287496996)
at commit `fba5acc7938eeccce6e03b178d3ac9b1ca308b1d` passed.
Evidence artifact `mysite-storable-reconciliation`, ID 17223050295.

| Version | Actual base runtime | Advisory range | Exact module and dist audit |
|---|---|---|---|
| 3.15 (audit positive control) | not tested | affected | 1 (CVE-2026-57433) |
| 3.32_01 | Perl 5.40.5 | affected by version range, absent separate backport evidence | 0 |
| 3.41 | Perl 5.44.0 | fixed | 0 |

Both digest-pinned upstream runtime bases loaded the expected module
and successfully performed normal freeze/thaw roundtrips. No malformed
serialized payload was used. The observation corroborates the effective
module metadata in the previous full-image comparison, but is not
a reproduction of the vulnerability or binary patch verification.

CPAN::Audit 20261212.001 / CPANSA::DB 20261214.001:
module and distribution lookups produced identical results, with and
without `--no-corelist`, and no reported query errors. The database
contains the correct advisory range (`<3.41`, `>=3.41`) and maps
Storable to the correct distribution. Its recorded distribution/core
version list includes 3.32 and 3.41 but omits 3.32_01. The positive
control 3.15 is known to the list and is correctly reported. This
strongly suggests a version-catalog coverage gap for 3.32_01, rather
than an absent advisory or incorrect module mapping. The precise
internal lookup mechanism was not independently traced.

### Follow-up

Retain the scanner discrepancy as evidence: a zero-result exact-version
query is not sufficient proof of absence of vulnerabilities, especially
for bundled, development-suffix or backported versions. Check installed
versions against authoritative ranges and upstream patch evidence when
the scanner disagrees. Revisit this with subsequent scanner/database
releases. No changes were made to the application, dependencies or Hive.


## Consolidated candidate validation — 2026-12-18

[Final validation run 50288770490](https://github.com/peter-kaagman/MySite/actions/runs/50288770490),
commit `56d59fb6c1be637d9eac28ad451553995001a2c0`, passed all job steps.
Evidence artifact: `mysite-container-validation`, ID 17222723527.
The reference is the existing v0.1.56 registry image, resolved as
`ghcr.io/peter-kaagman/mysite@sha256:7a767e9aaacfb6186332c9448a397df26d100ddf91d3719bee8b70476ce466af`.
The candidate is an isolated amd64 build, not a published release or a
live-pod inspection. Local candidate image ID:
`sha256:61d676bf862dfa97a192abf81147e734519e2f18104cc22b8d87ab8782e99ab1`.

### Final Trivy comparison

Both images were scanned with Trivy 0.69.3 and the same vulnerability
database (updated 2026-12-18 07:06:25 UTC).

| Metric | Production reference | Candidate |
|---|---:|---:|
| Image bytes | 146641069 | 144542336 |
| Debian packages | 128 | 102 |
| Findings | 2340 | 257 |
| Unique vulnerability IDs | 2085 | 132 |
| Critical | 2 | 0 |
| High | 307 | 58 |
| Medium | 1504 | 89 |
| Low | 503 | 94 |
| Unknown | 24 | 16 |

Findings decreased by 89.0%; 2098 package/ID pairs were removed and 15
added. The added pairs are confined to libjbig0 (one low finding) and
libtiff6 (one high, two medium, eleven low). The high finding is
CVE-2026-52490. No fixed version is reported for those added pairs by
this scan. See the artifact's `trivy-added.txt`, `trivy-removed.txt`
and raw reports. The applicability of these added findings (including
the high finding) remains under investigation, not suppressed or
accepted by this validation. Review them before approving release.
The other residual OS findings have not individually been assessed
by the Perl-specific runtime inspections.

### Regression and prior applicability decisions

The same 122 assertions passed in the ordinary candidate and in each
of the Net::Server, Plack and File::Temp instrumented runs (488
assertion executions, not 488 distinct cases). The candidate loaded
Perl 5.44.0, CPAN::Meta::YAML 0.021, Net::FTP 3.17 and Pod::Text
v6.1.1 from the expected locations (the latter three from Carton);
Storable 3.41 and File::Temp 0.2312 came from the interpreter tree.
Both optional HTTP XS accelerators remained absent.

- Net::Server/Starman: prior assessed source hashes match, and
  pre-loop and completed-request checks passed again.
- IO::Socket::SSL: PublicSuffix source hash matches, root-owned mode
  0444 and not writable by runtime user; isolated TLS correct-hostname
  success and wrong-hostname rejection passed without updater invocation.
- Plack: XSendfile source hash matches; no middleware load observed in
  37 completed-request hooks or at pre-loop.
- File::Temp: source hash matches, STANDARD safety level; zero safety
  level setters and zero _is_safe / _is_verysafe calls in the observed
  application paths; separate positive control passed.
- Storable and the three explicit core-module overrides: exact-version
  audit returned zero findings for each. The upstream Storable version
  range remains the basis of its fixed decision.

The manifest hashes are identical to the core-upgrade candidate recorded
in the File::Temp assessment. Earlier scoped applicability decisions
are supported again for this build; their limitations and configuration
assumptions still apply. The test did not verify actual Hive routing,
policy enforcement or pod configuration.

### Final CPAN audit

CPAN::Audit 20261212.001 / CPANSA::DB 20261214.001:
snapshot 24, installed local tree 24, interpreter library tree 8.
These scopes overlap; do not sum them. The scanner now runs on the
Perl 5.44 builder rather than the earlier 5.40 builder; the previous
snapshot count of 28 is not a like-for-like reduction attributable to
a lockfile change. Exact effective-version queries found one File::Temp
advisory and one interpreter advisory, both previously assessed above.
The remaining interpreter advisory is still affected; mitigation
verification and residual risk acceptance remain outstanding.
Bundled and shadowed copies remain visible to filesystem scans.
Reconcile any scanner/version-range discrepancies separately, rather
than interpreting aggregate counts as a reachability determination.

No production publication, deployment, merge or change to Hive was
performed. Review the final diff, residual risk and pending added OS
findings before release approval; verify the deployed configuration
after an explicitly approved rollout.


## TIFF backend removal — final validation 2026-12-18

The consolidated build had introduced 15 package/ID pairs through
libtiff6 and its libjbig0 dependency. The runtime library inventory
showed that Imager::File::TIFF linked to these libraries. The application
upload configuration permits JPEG, PNG, GIF and WebP, not TIFF.
The image reader also auto-detects file formats; a filename/MIME
allowlist alone does not establish that an installed TIFF decoder is
unreachable.

The Dockerfile now sets `IM_ENABLE=FT2,GIF,JPEG,PNG` for the
locked Carton installation, preserving the separate WebP distribution
and FT2 support, and no longer explicitly installs libtiff6.
See [Imager 1.041 installation documentation](https://metacpan.org/release/TONYC/Imager-1.041/view/lib/Imager/Install.pod)
and the [tagged Makefile.PL](https://github.com/tonycoz/imager/blob/v1.041/Makefile.PL).
No Perl dependency manifest or application source was changed.

[Validation run 50291735173](https://github.com/peter-kaagman/MySite/actions/runs/50291735173),
commit `f4af6a02159d9f01ae096874513a82e01f211ce5`, passed.
Evidence artifact: `mysite-container-validation`, ID 17224963232.
Build-time checks executed as the non-root runtime user verified
in-memory encode/decode of JPEG, PNG, GIF and WebP, absence of the
Imager TIFF module and encoder, and no installed libtiff6, libjbig0
or libtiff-tools package. All regression and runtime inspection
steps passed again. These tests are representative, not exhaustive
image-decoder or hostile-input testing.

Same immutable production reference, Trivy database update timestamp
2026-12-18 07:06:25 UTC:

| Metric | Production | Previous candidate | TIFF-free candidate |
|---|---:|---:|---:|
| Image bytes | 146641069 | 144542336 | 143970717 |
| Debian packages | 128 | 102 | 98 |
| Findings | 2340 | 257 | 242 |
| Unique vulnerability IDs | 2085 | 132 | 117 |
| Critical | 2 | 0 | 0 |
| High | 307 | 58 | 57 |
| Medium | 1504 | 89 | 87 |
| Low | 503 | 94 | 82 |
| Unknown | 24 | 16 | 16 |

Removed package/ID pairs relative to production: 2098; added: 0.
The 15 previously introduced findings are eliminated by removing the
components, not by suppressing advisories or asserting an upstream
fix. The prior pending added-OS-findings review is therefore closed
for this candidate. CPAN snapshot/local/interpreter audit totals
remain 24/24/8 (overlapping scopes). Prior scoped decisions and the
remaining Perl advisory, residual OS findings, and live-workload
verification limitations still apply.

No registry publication, merge, or Hive deployment was performed.
The final diff and remaining risks are subject to release review.
