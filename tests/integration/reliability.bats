#!/usr/bin/env bats

load "../helpers/test_helper.bash"

setup_release_remote() {
  make_repo
  make_bare_origin
  commit_file "chore: initial"
  git tag -a v1.0.0 -m "v1.0.0"
  git push origin main v1.0.0 >/dev/null 2>&1
}

# Fake npm: fails while npm-down exists, rejects a second publish.
make_fake_npm() {
  FAKE_BIN="$BATS_TEST_TMPDIR/fake-npm"
  mkdir -p "$FAKE_BIN"
  cat > "$FAKE_BIN/npm" <<SCRIPT
#!/usr/bin/env bash
if [ "\$1" = "--version" ]; then echo 11.5.1; exit 0; fi
if [ -f "$BATS_TEST_TMPDIR/npm-down" ]; then echo "npm error code E404" >&2; exit 1; fi
if [ -f "$BATS_TEST_TMPDIR/npm-published" ]; then
  echo "npm error You cannot publish over the previously published versions" >&2; exit 1
fi
cat package.json > "$BATS_TEST_TMPDIR/npm-published" 2>/dev/null || touch "$BATS_TEST_TMPDIR/npm-published"
SCRIPT
  printf '#!/usr/bin/env bash\necho v24.0.0\n' > "$FAKE_BIN/node"
  chmod +x "$FAKE_BIN/npm" "$FAKE_BIN/node"
}

@test "rerun finishes a release whose publish failed" {
  setup_release_remote
  make_fake_npm
  commit_file "fix: bug"
  touch "$BATS_TEST_TMPDIR/npm-down"

  PATH="$FAKE_BIN:$PATH" run "$ZERO_RELEASE_BIN" --plugins npm --branches main
  assert_failure
  assert_output_contains "use --resume"
  rm "$BATS_TEST_TMPDIR/npm-down"

  export GITHUB_OUTPUT="$BATS_TEST_TMPDIR/outputs"
  PATH="$FAKE_BIN:$PATH" GITHUB_RUN_ATTEMPT=2 run "$ZERO_RELEASE_BIN" --plugins npm --branches main
  assert_success
  assert_output_contains "Resumed v1.0.1"
  [ -f "$BATS_TEST_TMPDIR/npm-published" ]
  grep '^released=true$' "$GITHUB_OUTPUT"
  grep '^previous-tag=v1.0.0$' "$GITHUB_OUTPUT"
  grep '^bump=patch$' "$GITHUB_OUTPUT"
}

@test "rerun from the triggering commit moves to the release commit" {
  setup_release_remote
  make_fake_npm
  printf '{ "version": "1.0.0" }\n' > package.json
  git add package.json
  git commit -m "fix: bug" >/dev/null
  git push origin main >/dev/null 2>&1
  trigger="$(git rev-parse HEAD)"
  touch "$BATS_TEST_TMPDIR/npm-down"

  PATH="$FAKE_BIN:$PATH" run "$ZERO_RELEASE_BIN" --plugins package-json,git-commit,npm --branches main
  assert_failure
  rm "$BATS_TEST_TMPDIR/npm-down"
  git checkout -q -B main "$trigger"

  PATH="$FAKE_BIN:$PATH" GITHUB_RUN_ATTEMPT=2 run "$ZERO_RELEASE_BIN" --plugins package-json,git-commit,npm --branches main
  assert_success
  assert_output_contains "Resumed v1.0.1"
  grep '"version": "1.0.1"' "$BATS_TEST_TMPDIR/npm-published"
}

@test "resume skips npm when the version is already published" {
  setup_release_remote
  make_fake_npm
  commit_file "fix: bug"
  PATH="$FAKE_BIN:$PATH" run "$ZERO_RELEASE_BIN" --plugins npm --branches main
  assert_success

  PATH="$FAKE_BIN:$PATH" run "$ZERO_RELEASE_BIN" --resume --plugins npm --branches main
  assert_success
  assert_output_contains "already published; skipping"
}

@test "resume creates the missing GitHub release from the tag notes" {
  setup_release_remote
  commit_file "fix: bug"
  run "$ZERO_RELEASE_BIN" --branches main
  assert_success
  fake_bin="$BATS_TEST_TMPDIR/fake-curl"
  mkdir -p "$fake_bin"
  cat > "$fake_bin/curl" <<SCRIPT
#!/usr/bin/env bash
while [ "\$#" -gt 0 ]; do
  case "\$1" in
    --data) printf '%s' "\$2" > "$BATS_TEST_TMPDIR/payload"; shift ;;
    -o) printf '{"errors":[{"code":"already_exists"}]}' > "\$2"; shift ;;
  esac
  shift
done
printf '%s' "\$FAKE_STATUS"
SCRIPT
  chmod +x "$fake_bin/curl"

  PATH="$fake_bin:$PATH" FAKE_STATUS=201 GITHUB_REPOSITORY=user/repo GITHUB_TOKEN=x \
    run "$ZERO_RELEASE_BIN" --resume --plugins github-release --branches main
  assert_success
  assert_output_contains "created release v1.0.1"
  python3 -m json.tool "$BATS_TEST_TMPDIR/payload" >/dev/null
  grep '## v1.0.1.*### Bug Fixes' "$BATS_TEST_TMPDIR/payload"

  PATH="$fake_bin:$PATH" FAKE_STATUS=422 GITHUB_REPOSITORY=user/repo GITHUB_TOKEN=x \
    run "$ZERO_RELEASE_BIN" --resume --plugins github-release --branches main
  assert_success
  assert_output_contains "already exists; skipping"
}

@test "a first attempt does not publish an existing tag again" {
  setup_release_remote
  make_fake_npm
  commit_file "fix: bug"
  run "$ZERO_RELEASE_BIN" --branches main
  assert_success

  PATH="$FAKE_BIN:$PATH" GITHUB_RUN_ATTEMPT=1 run "$ZERO_RELEASE_BIN" --plugins npm --branches main
  assert_success
  assert_output_contains "No release-worthy commits found"
  [ ! -f "$BATS_TEST_TMPDIR/npm-published" ]
}

@test "resume finishes a prerelease on its own channel" {
  setup_release_remote
  git checkout -q -b beta
  commit_file "feat: next"
  run "$ZERO_RELEASE_BIN" --branches main --prerelease-branches beta
  assert_success

  run "$ZERO_RELEASE_BIN" --resume --json --branches main --prerelease-branches beta
  assert_success
  assert_output_contains '"nextVersion": "1.1.0-beta.1"'
  assert_output_contains '"previousTag": "v1.0.0"'
}

@test "a concurrent push leaves neither tag nor release commit on the remote" {
  setup_release_remote
  other="$BATS_TEST_TMPDIR/other"
  git clone -q -b main "$BARE_ORIGIN" "$other"
  commit_file "fix: mine"
  git -C "$other" -c user.name=o -c user.email=o@example.com commit -q --allow-empty -m "fix: other"
  git -C "$other" push -q origin main
  remote_before="$(git --git-dir="$BARE_ORIGIN" rev-parse main)"

  run "$ZERO_RELEASE_BIN" --plugins changelog,git-commit --branches main
  assert_failure
  assert_output_contains "nothing was released"
  [ -z "$(git --git-dir="$BARE_ORIGIN" tag --list v1.0.1)" ]
  [ -z "$(git tag --list v1.0.1)" ]
  [ "$(git --git-dir="$BARE_ORIGIN" rev-parse main)" = "$remote_before" ]
}

@test "mentioning BREAKING CHANGE in prose is not a breaking change" {
  make_repo
  commit_file "chore: initial"
  git tag v1.0.0
  commit_file "docs: explain how BREAKING CHANGE footers work"
  commit_file_with_body "docs: more" "This is not a BREAKING CHANGE: just prose."

  run "$ZERO_RELEASE_BIN" analyze --branches main
  assert_success
  assert_output_contains "No release-worthy commits found"
}

@test "BREAKING CHANGE inside a squash merge list is breaking" {
  make_repo
  commit_file "chore: initial"
  git tag v1.0.0
  commit_file_with_body "fix: squash" $'* fix: one\n\n* BREAKING CHANGE: drops Node 18'

  run "$ZERO_RELEASE_BIN" --dry-run --branches main
  assert_success
  assert_output_contains "Next version: 2.0.0"
  assert_output_contains "**BREAKING CHANGE**: drops Node 18"
}

@test "tags outside the branch history are ignored" {
  make_repo
  commit_file "chore: initial"
  git tag v1.0.0
  git checkout -q -b v2
  commit_file "feat!: two"
  git tag v2.0.0
  git checkout -q main
  commit_file "fix: maintenance"

  run "$ZERO_RELEASE_BIN" analyze --json --branches main
  assert_success
  assert_output_contains '"nextVersion": "1.0.1"'
}

@test "colliding with an unmerged tag explains how to recover" {
  make_repo
  commit_file "chore: initial"
  git tag v1.0.0
  git checkout -q -b lost
  commit_file "fix: lost"
  git tag v1.0.1
  git checkout -q main
  commit_file "fix: bug"

  run "$ZERO_RELEASE_BIN" --no-push --branches main
  assert_failure
  assert_output_contains "Tag already exists: v1.0.1"
  assert_output_contains "not part of the history of main"
}

@test "options without a value fail instead of hanging" {
  make_repo
  for option in --branches --plugins --tag-format --changelog-file --package-json --prerelease-branches --prerelease-branch; do
    run perl -e 'alarm 10; exec @ARGV' "$ZERO_RELEASE_BIN" analyze "$option"
    [ "$status" -eq 1 ]
    assert_output_contains "Missing value for option: $option"
  done
  run "$ZERO_RELEASE_BIN" analyze --branches --json
  [ "$status" -eq 1 ]
}

@test "annotated tags keep Markdown headings" {
  setup_release_remote
  commit_file "fix: bug"
  run "$ZERO_RELEASE_BIN" --branches main
  assert_success
  git tag -l --format='%(contents)' v1.0.1 | grep '^## v1.0.1$'
  git tag -l --format='%(contents)' v1.0.1 | grep '^### Bug Fixes$'
}

@test "shallow clone without tags fails with guidance" {
  setup_release_remote
  commit_file "fix: bug"
  git push origin main >/dev/null 2>&1
  git clone -q --depth 1 -b main "file://$BARE_ORIGIN" "$BATS_TEST_TMPDIR/shallow"
  cd "$BATS_TEST_TMPDIR/shallow"

  run "$ZERO_RELEASE_BIN" analyze --branches main
  assert_failure
  assert_output_contains "fetch-depth: 0"
}
