# Phase 6. Give readers a verified direct download

[Master plan](../2026-12-26-reader-performance-and-offline-reliability.md) · Separate documentation increment at the first phase boundary after the matching release is public · A6

**Outcome.** The README offers a direct, versioned DMG link alongside the release notes and known issues. The user can still install both voices from one complete download. The direct link removes a navigation step. It does not reduce bytes or guarantee browser resume.

## Start with the missing evidence

At planning time [README.md:12-16](../../../README.md#L12-L16) points to the 1.0.2 release page. There is no separate link to a DMG. The remote tag check did not find `v1.0.2`. Only a beta range transfer was tested. [2026-12-26-reader-performance-and-offline-reliability.md:28-38](../../../docs/research/2026-12-26-reader-performance-and-offline-reliability.md#L28-L38)

This can run before phase 3, in sequence with the other work. It does not need the memory trial. Own only that README paragraph. Check the version and release conventions at [rpi-release.md:8-15](../../../.rpi/project/rpi-release.md#L8-L15), [set-version:2-17](../../../Scripts/set-version#L2-L17) and [release-evidence:38-51](../../../Scripts/release-evidence#L38-L51). Use the actual public asset URL from the release. Never publish a predicted URL, an expiring redirect or a link to an earlier beta. Keep the notes, system requirements, application replacement instructions and column warning. Keep version management outside this change.

## Automated acceptance and execution order

For the version advertised at the recorded tip, run these read-only commands. If the paragraph has changed, verify the newly advertised release instead and record the reason.

```sh
git ls-remote --refs origin refs/tags/v1.0.2
gh api repos/juan294/captalo/releases/tags/v1.0.2 --jq '{tag_name,draft,prerelease,published_at,html_url,assets:[.assets[]|{name,size,digest,browser_download_url}]}'
git diff --check
```

```text
@ verify download(release, approved asset evidence) -> eligible README link
do:
  1. Require the exact public production tag, notes, one matching DMG, size and digest.
  2. Fetch the canonical URL anonymously through redirects in a task-owned directory.
     Verify the complete byte count and SHA-256 against the approved release evidence.
  3. Repeat with a bounded slow transfer. Keep the strong validator and received offset.
     Interrupt the client before completion and reconnect through the canonical URL.
  4. Test resume separately. Count success only on 206 with exact Content-Range,
     stable total length and matching strong validator. Join only matching bytes and
     verify the assembled digest. With no strong validator use a fresh full download.
  5. Add the direct link next to the notes. Extract both links from the edited Markdown.
     Verify their destinations against the same release metadata and check the rendered labels.
fail: 200 on resume -> never append. Record failed resume and verify a fresh full download.
fail: missing release, changed object, unavailable digest or invalid full file -> omit the new link
```

Use the beta test's 64 KiB/s limit for a bounded final 256 KiB range. Interrupt after 32 KiB of that range. Supply the verified prefix from the complete copy and compare the resumed suffix byte for byte. Verify the assembled full image too. This tests the server's range behavior without spending hours on a throttled full download. A full response after interruption does not pass resume. If the full public download still matches the approved digest, the link is eligible without a resume claim. Test a mismatched validator locally with synthetic bytes and assert they are never spliced. Keep raw redirects and temporary files out of the repository.

Before editing, the independent check must identify the missing direct asset link alongside the existing notes link. Afterwards require exactly the intended notes and DMG destinations in Get started. Repeat the check after changing the version in a temporary copy. It must reject stale or mixed versions. Run the master gate on the local documentation change. Do not edit release workflows or publish anything.

## Manual acceptance and stop

Inspect the rendered paragraph once for distinguishable link names and visible known issues. No new app installation is needed for a link change. Browser policy and client support can affect the real transfer. Claim only what the measured client completed. If the final asset cannot be verified, leave this optional edit out and report the failed boundary. Previously accepted app work remains independent.
