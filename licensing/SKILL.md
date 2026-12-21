---
name: licensing
description: "Pick a project license and check every dependency license, including transitive ones, for compatibility, attribution, and distribution obligations."
---

Licenses decide what others may do with a project and what the project may do with its dependencies. Treat license choice and dependency license checks as part of engineering, not an afterthought: choose the project license deliberately, check every direct and transitive dependency, and keep attribution current. Source material: https://docs.rigiity.com/handbook/legal/licensing-of-our-work.md and https://docs.rigiity.com/handbook/tech-protocols/security-guidelines.md (see evaluating dependencies and tools).

## Picking a project license

Ask the user; do not pick a license unilaterally. Settle:

- Open source or proprietary? If open source, permissive or copyleft?
- How is it distributed: source, binaries, a hosted service, or several?
- Must derivative works stay open? Does network use need to trigger sharing?
- Do patents matter? Do you need an explicit patent grant?
- What attribution and NOTICE obligations are acceptable?
- Is commercial use allowed? Is the project code, documentation, assets, or a mix?
- Is dual licensing or a commercial license planned?

Common choices and their tradeoffs. Read the actual license text before committing:

- **MIT, BSD-2-Clause, BSD-3-Clause, ISC:** permissive; keep copyright and permission notices; no explicit patent grant. BSD-3-Clause adds a non-endorsement clause.
- **Apache-2.0:** permissive; explicit patent grant and patent termination; requires preserving NOTICE content when present and attribution notices.
- **MPL-2.0:** file-level copyleft; modified MPL files stay under MPL, while other files can use other licenses; explicit patent grant.
- **LGPL-2.1, LGPL-3.0:** weak copyleft for libraries; allows linking with proprietary works under conditions. Dynamic linking to a library already on the user's system generally avoids conveying its source; static linking requires providing object files so users can relink, and conveying the library requires its source.
- **GPL-2.0, GPL-3.0:** strong copyleft; distributing a derivative work requires providing the corresponding source under the GPL. GPL-3.0 adds an explicit patent grant and is compatible with Apache-2.0; GPL-2.0-only is not compatible with Apache-2.0 or GPLv3 (GPL-2.0-or-later can be used under GPLv3).
- **AGPL-3.0:** strong copyleft that also requires source for users interacting with the software over a network.
- **Proprietary / all rights reserved:** no open license; default copyright applies unless a license or agreement grants rights.
- **CC0-1.0, CC BY 4.0, CC BY-SA 4.0, CC BY-NC-SA 4.0:** content and data tools, not recommended for software. CC0 is a public domain dedication; CC BY requires attribution; CC BY-SA adds share-alike; CC BY-NC-SA adds a non-commercial restriction. CC BY-SA 4.0 has a one-way compatibility mechanism with GPLv3 for content integrated into software.

Starting points to discuss with the user: MIT or Apache-2.0 for permissive software (Apache-2.0 when an explicit patent grant matters); MPL-2.0 or LGPL for library-level copyleft; GPL for strong project-level copyleft; AGPL when network use must trigger sharing; proprietary for closed source; CC BY or CC BY-SA for content; CC0 for data or public-domain dedication. Confirm the choice and read the license text before committing.

Mixed-material projects: keep separate licenses for code, documentation, and brand assets, and state which license applies to which files. Include the full license text in LICENSE files, and NOTICE for third-party attribution. Record the choice and why in the README or project brief. Trademarks, logos, and brand assets are separate from copyright licenses; do not assume the code license covers them.

## Finding dependencies, including transitive

Check the whole graph, not just the top-level manifest. Use the package manager's dependency tree or lockfile, for example `npm ls --all`, `cargo tree`, `go mod graph`, `mvn dependency:tree`, `gradle dependencies`, `dotnet list package --include-transitive`, or `uv tree`, or the equivalent for the stack.

Include:

- Direct and transitive dependencies.
- Runtime, build, dev, test, optional, and peer dependencies.
- Vendored code, copied snippets, generated code, fonts, icons, images, and data files.
- CI actions, build tools, and container base images.

A trusted license scanner is useful when the project already has one or when a standard tool is pinned and audited; for small dependency sets, reading the manifests and license files is fine. Do not add a heavy tool just to scan.

## Checking every license

- Read the actual license file or license metadata, not only the registry field. Look for LICENSE, COPYING, NOTICE, SPDX headers, and the package's source repository.
- Record SPDX identifiers where possible. Use current forms such as `GPL-3.0-only` or `GPL-3.0-or-later`, not deprecated aliases. Check the OSI license list (https://opensource.org/licenses) and SPDX license list (https://spdx.org/licenses/) when unsure whether a license is open source or what its identifier is.
- Flag UNKNOWN or missing licenses: no license means all rights reserved, so there is no permission to use or redistribute it.
- Watch for custom, source-available, or non-OSI-approved licenses; read their terms and treat them as restricted.
- Check dual licenses: pick one compatible option and record which one.
- Check license changes across versions; pin the version and re-check on upgrades.
- Keep an inventory: package, version, direct or transitive, use (runtime/dev/build/asset), license, obligations, compatibility verdict, action.

## Compatibility rules of thumb

These are first-pass rules. Read the actual license texts and confirm the specific combination; when the answer is genuinely ambiguous or high-risk, recommend legal review rather than guessing. Compatibility is directional: code under one license may fit a project under another while the reverse does not.

- Permissive dependencies (MIT, BSD, ISC, Apache-2.0) can generally be used in permissive and copyleft projects when attribution and NOTICE obligations are met. Apache-2.0 is compatible with GPLv3 but not with GPL-2.0-only; the ASF notes that GPLv3 code cannot be included in an Apache-2.0 project.
- Copyleft dependencies impose obligations on distributed works: MPL is file-level, LGPL has linking conditions, GPL requires source for distributed derivatives, and AGPL extends that to network use.
- Proprietary projects can generally use permissive dependencies. Watch LGPL static linking and relinking requirements, GPL/AGPL obligations, and custom or source-available terms.
- Non-commercial licenses block commercial use. CC licenses are for content, not software.
- Dev/test-only dependencies are usually not distributed with the product, so their obligations are narrower, but audit them anyway and check whether their output or generated code is distributed.
- Assets, fonts, icons, data, and copied snippets carry their own licenses; do not assume the code license covers them.
- Preserve attribution: keep copyright notices, license texts, and NOTICE entries; do not strip headers from vendored code; mark generated artifacts.

## When a license is a problem

Report the package, version, license, and why it is a problem. Options are to replace it with a compatible alternative, vendor or write the small part ourselves, get permission or a commercial license, or change the project license if the user agrees. Do not rely on technical workarounds to avoid license obligations; if the combination is unclear, recommend legal review. Open problems carry into the completion report's Open items.

Related: `dependencies` for dependency decisions, `security` for supply-chain and provenance hygiene, `project-setup` for the initial license choice, and `audit` for repository compliance.

## Next in the chain

- License chosen or inventory checked? Record the result, update LICENSE and NOTICE, carry the result into the completion report (clean checks and resolved problems under Checks, open problems under Open items), and run `audit` for the repository check.
- Adding or upgrading a dependency? Use `dependencies` for the dependency decision, then re-check its license here.
- Unclear compatibility? Surface the specific licenses and combination to the user and recommend legal review.
- Project setup? `project-setup` covers the initial license decision and repository baseline.
