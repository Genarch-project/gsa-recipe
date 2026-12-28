# Contributing recipes

Follow the [Genarch contribution guide][genarch-contributing] and
[code of conduct][genarch-conduct] for the shared contribution, issue,
pull request, and commit rules. This guide covers recipe-specific work and
validation.

The recipes target clean Arch installations on AMD laptops with AMD CPUs and
amdgpu or radeon graphics. You may trim Intel- or NVIDIA-only firmware, drivers,
and code paths. Name the platform affected by a trim and keep any paths a
supported feature needs.

Use recipe comments to explain non-obvious code, kernel options, and packaging
decisions. Submit the inputs needed to reproduce the build. Keep downloaded
sources, signatures, key caches, build output, logs, and local profiles out of
the change.

For recipe changes, open the pull request against `Genarch-project/gsa-recipe:main`.
In the validation section, name the affected recipe IDs and split outputs,
the phase you verified, and any catalog work the change requires. Link a
companion engine pull request when the change spans both repositories.

[genarch-contributing]: https://github.com/Genarch-project/.github/blob/main/CONTRIBUTING.md
[genarch-conduct]: https://github.com/Genarch-project/.github/blob/main/CODE_OF_CONDUCT.md

## Contents

- [Recipe changes](#recipe-changes) (line 39)
  - [Source verification and signing keys](#source-verification-and-signing-keys) (line 67)
  - [Provides discipline](#provides-discipline) (line 87)
- [Optimization and trimming standard](#optimization-and-trimming-standard) (line 105)
- [Validation](#validation) (line 136)
- [Topology and ABI coupling](#topology-and-abi-coupling) (line 179)
- [Adding recipe-local topology](#adding-recipe-local-topology) (line 189)
- [Staging a recipe catalog](#staging-a-recipe-catalog) (line 210)
  - [Before committing](#before-committing) (line 223)
  - [Publishing and verifying](#publishing-and-verifying) (line 255)

## Recipe changes

1. Work in the recipe base directory under `packages/<id>/`. Name the
   intended outputs for split recipes. GSA targets take precedence over
   official Arch and AUR targets, in that order. Check for unintended
   shadowing when adding recipe or output names.
2. Keep upstream attribution, package-local license files, checksums, and
   source URLs intact.
3. Put patches, hooks, install files, and desktop assets next to the recipe.
   Explain why compatibility patches are needed. Check both the recipe and root
   `.gitignore` when adding assets. Add exceptions for new paths as needed,
   including new subdirectories, and use `git check-ignore -v <asset>` to
   identify any ignore rule that still applies. Check that the recipe's
   `.gitignore` itself can be staged.
4. Add the recipe under `packages/<id>/` and declare its ID, groups and update
   mode in `gsa.toml`.
5. Declare dependencies in the PKGBUILD. Put any additional GSA requirements,
   providers or bootstrap choices in the same recipe’s `gsa.toml`. Record
   coupled-batch tags there. See `AGENTS.md` rules 13, 14 and 23.
6. Review the executable recipe before evaluating it. From the repository root,
   set `id` to the recipe base and regenerate its metadata. Keep any generator
   and generated files together.

   ```sh
   bash -n "packages/$id/PKGBUILD"
   GIT_CONFIG_COUNT=0 makepkg --printsrcinfo --dir "packages/$id" > "packages/$id/.SRCINFO"
   ```

### Source verification and signing keys

- Keep source verification enabled. Preserve signature markers and resolve
  verification failures before proceeding. Keep `--skippgpcheck` out of the
  verification workflow.
- Use signature verification for signed release artifacts and GPG-signed
  tags. For a signed Git tag pinned with `#tag=`, add `?signed` and pin the actual
  signer in `validpgpkeys`. Preserve `?signed` on pinned `#commit=` sources
  that support signature verification. Unsigned tags, lightweight tags, and SSH-signed
  tags use TLS for fetch verification.
- Use a plain Git URL for a floating source when upstream signs only tags.
- To verify a signing key, identify the signer with `git verify-tag <tag>` or
  `gpg --verify`, as appropriate. Use
  `gpg --list-keys --with-subkey-fingerprint <primary-fingerprint>` to match
  a signing subkey to its primary key. Confirm the signer against key material
  published by upstream before adding the actual signer's fingerprint to
  `validpgpkeys`. Comment on the key's role and import the verified key
  locally so the build can check the signature.
- If you cannot confirm the fingerprint, stop and report the mismatch.

### Provides discipline

Toolchain `-git` packages carry *versioned* provides
(`provides=("meson=${pkgver}")`): an unversioned provide cannot satisfy a
`>=N` makedepend, and pacman silently falls back to the conflicting repo
package. Every library-shipping package declares *bare* soname provides
(`libfoo.so`); makepkg then auto-versions them from the packaged ELF soname.
Request a capability through its virtual (`java-runtime`, `java-environment`,
`libgl`, …), never through one concrete provider — Arch's OpenJDK packages
are mutually exclusive, so naming `jre-openjdk` can make pacman demand
removal of a package the dependency graph needs. Provides live in
`.PKGINFO`, so a provides change requires a real rebuild (`makepkg -Rf` only
repackages):

```sh
tar -xOf <archive>.pkg.tar.zst .PKGINFO | grep provides
```

## Optimization and trimming standard

GSA supplies compiler and linker defaults through its generated makepkg
configuration. See the [optimization playbook](AGENTS.md#4--optimization)
for package-specific exceptions.

- Leave baseline optimization, CPU targeting, linker, LTO, and hardening flags
  to GSA. Add flags only for a specific package requirement and explain why.
- To remove a shipped flag, use a targeted substitution such as
  `CFLAGS=${CFLAGS/-fno-math-errno/}` to preserve the other flags.
- Declare the compiler family for compiler-specific flags. Use the
  `toolchain=gcc` or `toolchain=clang` topology tag or an explicit compiler
  in the PKGBUILD. GSA refuses ambiguous toolchain selections.
- Document any explicit CPU target the recipe requires. Use
  `GSA_TARGET_CPU` where the recipe supports it as a selection input.
- When trimming a feature, remove its packaging paths, split outputs,
  dependencies, and checks together. Keep tests that support maintained
  features or train PGO. Preserve maintained capabilities such as kernel module
  compression, GTK4 Vulkan rendering, Rust profiling, OpenCL headers, and
  printing. Verify the remaining paths and regenerate `.SRCINFO`.
- Follow the [build guide](https://github.com/Genarch-project/gsa-pm/blob/main/docs/design/build-guide.md) for mold, LTO, and PGO
  configuration. When a recipe trains with `-fprofile-generate`, call the
  shared payload check in `lib/pgo.sh` as the last statement of each affected
  package function. Add a fixture for a new PGO family and extend the shared
  check when it encounters a new payload pattern.
- Package workload-specific PGO as a `-pgo-<workload>` variant with a versioned
  provide and a conflict against the base recipe. Keep the base recipe on
  plain LTO.
- Resolve recipe failures directly. Avoid using `!check` or `autodeps` to hide
  a failure.

## Validation

**Run the related tests before every commit.** Fix failures and rerun after
the last edit. Record the commands and results in the pull request. A skipped,
unavailable or failing required check blocks the commit.

1. For a recipe change, verify the affected phase in a disposable copy.
   For a preparation fix, use `GIT_CONFIG_COUNT=0 makepkg --nobuild` with an
   isolated `BUILDDIR`. Use a focused fixture for the failure when possible.
2. Stage all recipe inputs, including added and removed assets. Regenerate
   and stage the [catalog](#staging-a-recipe-catalog) for any change to
   bundled files, recipe membership, metadata or shared policy. A PKGBUILD-only
   change still changes the bundle SHA-256.
3. From the checkout root, run the following checks for recipe changes.
   Use the development workspace with no explicit catalog URL. Read the audit
   findings even on exit zero. Repeat the plan for affected groups and split
   outputs. For a removal, check surviving consumers.

   ```sh
   gsa -Sl
   gsa -Ma
   gsa -S --dry-run --leaf "$id"
   bash tests/run-all.sh
   ```

4. The full suite is compulsory for recipe, topology, shared policy, catalog
   and test infrastructure changes. It includes `recipe-sources.sh`,
   `recipe-catalog.sh` and `recipe-manifest.sh`. Use
   `bash tests/run-all.sh recipe` for a focused iteration. For documentation
   alone, check affected commands, links and any related fixtures.
5. Review `git diff --cached` and run `git diff --cached --check`. The exporter
   reads tracked paths from the index and contents from disk. Confirm
   `git diff --exit-code -- packages config lib manifest.json` so the tested
   inputs match the commit. Use a clean worktree for partial changes.

The fixture runner discovers shell fixtures automatically. Keep each fixture
isolated under `$TMPDIR` and safe to run in parallel. Engine changes belong
in `Genarch-project/gsa-pm`.

Use a syntax check or focused fixture for the behavior under review. When a
change affects build or install orchestration, use fake build or install
commands and check the relevant exit status and child-process cleanup.

## Topology and ABI coupling

Keep ABI-coupled packages in the same documented batch. LLVM consumers,
Rust, Qt private-API modules, ROCm, and the system replacement packages are
not ordinary independent leaf updates. Batch membership is declared in the
`tags` field of the recipe's `gsa.toml`
(`abi=must` / `abi=should`); the batch itself is derived from the edge graph.
Explain new edges in the pull request. Update the documented recipe rules
when you change the operational contract.

## Adding recipe-local topology

Scaffold a new recipe after reviewing the
PKGBUILD and generating its committed `.SRCINFO`:

```sh
python3 tools/recipe-metadata.py scaffold packages/foo --group stable
```

Scaffolding defaults to stable updates. Pass `--update-mode devel` or
`--update-mode weekly-snapshot` where appropriate.

Put additional GSA-only requirements and capabilities in the recipe's
`gsa.toml` under `depends` and `provides`. The exporter copies those declarations
into the generated catalog. Set `checks = true` when the recipe's
build enables makepkg checks so that check dependencies participate in
scheduling. To investigate a built archive, run
`python3 tools/recipe-metadata.py evidence <recipe-dir> <archive>`. The
tool compares declarations with `.PKGINFO` and lists ELF dependencies and
sonames without running recipe code or packaged binaries.

## Staging a recipe catalog

GSA selects bundles by the SHA-256 values in the published root
`manifest.json`. Each recipe's `source_tree` records the Git tree ID of
its staged `packages/<id>` directory, including symlinks and executable bits.
Recipes with symlinks also carry a `source_links` map from recipe-relative
paths to original link text. Each link must use the canonical relative path
directly to a tracked regular file in the same recipe. The archive contains
a copy of that file.
A source push without a matching manifest can block clients that check the
source tree or leave older clients on the previous recipe.
Keep the recipe and matching manifest together in the candidate for `main`.

### Before committing

Use a clean release worktree with the reviewed changes staged. Choose an
unused release tag in advance, for example `catalog-YYYY-MM-DD-N`. Set
`tag` to that value. The tag must be independent of the pending commit hash.

```sh
stage=$(mktemp -d)
base="https://github.com/Genarch-project/gsa-recipe/releases/download/$tag"
python3 tools/recipe-catalog.py --output "$stage/bundles" --bundle-base-url "$base"
```

The exporter rejects tracked inputs that differ from the staged files.
It checks local sources, install scripts and changelogs declared
in `.SRCINFO`, honors `FETCHED-ONLY`, copies in-recipe links to tracked files,
and runs `gsa --check-recipe-catalog`. Use `--gsa` for a candidate binary.

For a full release, copy `$stage/bundles/manifest.json` to the repository
root. For an incremental release, start with that generated manifest and
retain the previous bundle URL for each matching recipe ID and unchanged
SHA-256. Keep the generated metadata and shared policy. Stage the result.

```sh
git add manifest.json
bash tests/recipe-manifest.sh
```

This offline check regenerates all bundles and compares their digests,
digest filenames, metadata, membership and policy with the root manifest.
It permits multiple release tags. Complete [validation](#validation) before
committing. Keep staged bundles outside the checkout for publication.

### Publishing and verifying

1. Obtain explicit publication approval. Upload every newly referenced
   digest-named tarball to the chosen GitHub release. Keep earlier releases
   available for existing URLs and cached manifests. GitHub allows up to
   [1,000 assets per release](https://docs.github.com/en/repositories/releasing-projects-on-github/about-releases).
2. **Before pushing the manifest to main**, download each new bundle from
   its exact manifest URL and compare its SHA-256 with the manifest. Stop
   on missing assets or mismatches. A local catalog check cannot establish
   that a remote asset exists. Fetch the organization's `main`, then run this from
   the release commit in Bash with `jq` installed. The example uses
   `upstream` for the organization. Use `origin` if you cloned the
   organization repository directly.

   ```bash
   (
     set -euo pipefail
     git show upstream/main:manifest.json > "$stage/previous.json"
     git show HEAD:manifest.json > "$stage/candidate.json"
     jq -r --slurpfile old "$stage/previous.json" '
       ([.recipes[].bundle] - [$old[0].recipes[].bundle])[]
       | [.sha256, .url] | @tsv
     ' "$stage/candidate.json" > "$stage/changed.tsv"
     while IFS=$'\t' read -r digest url; do
       curl -fsSL --proto '=https' "$url" -o "$stage/download"
       printf '%s  %s\n' "$digest" "$stage/download" | sha256sum -c -
     done < "$stage/changed.tsv"
   )
   ```

3. After pushing, compare the production response with the committed bytes.

   ```sh
   endpoint=https://raw.githubusercontent.com/Genarch-project/gsa-recipe/main/manifest.json
   curl -fsSL "$endpoint" -o "$stage/live.json"
   git show HEAD:manifest.json | cmp - "$stage/live.json"
   ```

4. From outside any checkout, verify each changed target against the
   organization catalog. Use a temporary configuration to select the organization
   endpoint and compare the cached manifest with the live response.

   ```sh
   printf 'recipe_manifest_url = %s\n' "$endpoint" > "$stage/verify.conf"
   (cd "$stage" && env -u GSA_RECIPE_CATALOG_SHA256 GSA_CONF="$stage/verify.conf" \
     gsa -S --dry-run --leaf "$id")
   key=$(printf %s "$endpoint" | sha256sum | cut -d' ' -f1)
   cmp "$stage/live.json" "${XDG_CACHE_HOME:-$HOME/.cache}/gsa/catalogs/$key.json"
   ```
