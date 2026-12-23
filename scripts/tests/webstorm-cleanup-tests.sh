#!/bin/zsh
# Offline test of scripts/selftest/typing/webstorm-cleanup.sh on a made-up WebStorm settings
# folder: it removes the self test's expired entries and workspace files and keeps everything
# else, byte for byte.
# Side effects: builds
#
# Usage: scripts/tests/webstorm-cleanup-tests.sh
#
# Cases: an expired temporary project in Trusted Locations, Recent Projects and lastOpenedProject;
# expired opened files with the self test's name and one listed only in the ledger; a run in
# progress (its file still exists) and the user's own projects and files, all kept; workspace files
# of the self test (removed) and of the user and of a mixed project (kept); --dry-run changing
# nothing; a file whose entry shares a line with another element, left unchanged; the backup copy
# giving back the original. Everything happens in a temporary folder, deleted at the end.
#
# Exit status: 0 every case passed; 1 a case failed; 2 the tool did not build.
set -uo pipefail
ROOT="${0:A:h:h:h}"
source "$ROOT/scripts/lib/log.sh"
source "$ROOT/scripts/lib/test.sh"

T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
TMP="$T/tmp"                     # stands for $TMPDIR
S="$T/settings"
mkdir -p "$TMP/tmp.LIVErun1" "$S/options" "$S/workspace" "$T/state"
: > "$TMP/tmp.LIVErun1/lynkkey-selftest-webstorm.txt"   # a run in progress
GONE_PROJECT="$TMP/lynkkey-selftest-webstorm.txt"
LIVE_FILE="$TMP/tmp.LIVErun1/lynkkey-selftest-webstorm.txt"
GONE_FILE="$TMP/tmp.GONErun1/lynkkey-selftest-webstormterm.txt"
LEDGER_FILE="$TMP/elsewhere/typed.txt"               # the self test's only by the ledger
USER_FILE="$TMP/notes.txt"

cat > "$S/options/trusted-paths.xml" <<EOF
<application>
  <component name="Trusted.Paths">
    <option name="TRUSTED_PROJECT_PATHS">
      <map>
        <entry key="\$USER_HOME\$/Projects/mine" value="true" />
        <entry key="$GONE_PROJECT" value="true" />
      </map>
    </option>
  </component>
</application>
EOF
cat > "$S/options/recentProjects.xml" <<EOF
<application>
  <component name="RecentProjectsManager">
    <option name="additionalInfo">
      <map>
        <entry key="\$USER_HOME\$/Projects/mine">
          <value>
            <RecentProjectMetaInfo projectWorkspaceId="MINE">
              <option name="build" value="WS-1" />
            </RecentProjectMetaInfo>
          </value>
        </entry>
        <entry key="$GONE_PROJECT">
          <value>
            <RecentProjectMetaInfo projectWorkspaceId="GONE">
              <option name="build" value="WS-1" />
            </RecentProjectMetaInfo>
          </value>
        </entry>
      </map>
    </option>
    <option name="lastOpenedProject" value="$GONE_PROJECT" />
  </component>
</application>
EOF
cat > "$S/options/externally-opened-files.xml" <<EOF
<application>
  <component name="ExternallyOpenedFiles">
    <option name="EXTERNALLY_OPENED_FILE_PATHS">
      <list>
        <option value="$USER_FILE" />
        <option value="$GONE_FILE" />
        <option value="$LIVE_FILE" />
        <option value="$LEDGER_FILE" />
      </list>
    </option>
  </component>
</application>
EOF
workspace() { # name root-url...
  local name=$1; shift
  { print '<project>'; print '  <component name="ProjectRoots">'
    for u in "$@"; do print -r -- "    <project-root url=\"file://$u\" />"; done
    print '  </component>'; print '</project>'; } > "$S/workspace/$name.xml"
}
workspace GONE "$GONE_FILE"
workspace MINE "$USER_FILE"
workspace MIXED "$GONE_FILE" "$USER_FILE"
workspace LIVE "$LIVE_FILE"
print -r -- "file	$LEDGER_FILE" > "$T/state/ledger.tsv"
print -r -- "file	$LIVE_FILE" >> "$T/state/ledger.tsv"
cp -Rp "$S" "$T/original"

# webstorm-cleanup.sh keeps its ledger under build/; this test gives the tool a ledger of its own.
source "$ROOT/scripts/lib/swift-tool.sh"
TOOL="$(lynkkey_swift_tool webstorm-settings "$ROOT/scripts/selftest/typing/WebStormSettings.swift")" || exit 2
prune() { "$TOOL" prune --settings "$S" --tmp "$TMP" --ledger "$T/state/ledger.tsv" --backup "$T/backup" "$@"; }

has() { grep -qF -- "$2" "$S/$1"; }
lacks() { ! grep -qF -- "$2" "$S/$1"; }

log_step "--dry-run"
prune --dry-run > "$T/dry.out"
expect_status "--dry-run liệt kê 6 mục" 0 grep -q $'^summary\tremoved 6\tskipped 0$' "$T/dry.out"
expect_status "--dry-run không đổi file nào" 0 diff -rq "$T/original" "$S"

log_step "Gỡ"
prune > "$T/run.out"; rc=$?
expect_status "mã thoát 0, 6 mục" 0 [ $rc -eq 0 -a "$(tail -1 "$T/run.out")" = $'summary\tremoved 6\tskipped 0' ]
expect_status "Trusted Locations: còn dự án của người dùng" 0 has options/trusted-paths.xml 'Projects/mine'
expect_status "Trusted Locations: hết dự án tạm" 0 lacks options/trusted-paths.xml "$GONE_PROJECT"
expect_status "Recent Projects: còn dự án của người dùng" 0 has options/recentProjects.xml 'projectWorkspaceId="MINE"'
expect_status "Recent Projects: hết dự án tạm và lastOpenedProject trỏ tới nó" 0 lacks options/recentProjects.xml "$GONE_PROJECT"
expect_status "file đã mở: còn file của người dùng và của lượt đang chạy" 0 \
  zsh -c "grep -qF -- '$USER_FILE' '$S/options/externally-opened-files.xml' && grep -qF -- '$LIVE_FILE' '$S/options/externally-opened-files.xml'"
expect_status "file đã mở: hết file của self-test (theo tên và theo sổ)" 0 \
  zsh -c "! grep -qF -- '$GONE_FILE' '$S/options/externally-opened-files.xml' && ! grep -qF -- '$LEDGER_FILE' '$S/options/externally-opened-files.xml'"
expect_status "workspace: chỉ GONE đi, MINE, MIXED, LIVE còn" 0 \
  [ "$(ls "$S/workspace" | tr '\n' ' ')" = "LIVE.xml MINE.xml MIXED.xml " ]
expect_status "mọi file còn đọc được" 0 xmllint --noout "$S"/options/*.xml
expect_status "chỉ xoá dòng, không thêm hay sửa dòng nào" 0 \
  zsh -c "! diff -r '$T/original/options' '$S/options' | grep -q '^>'"
expect_eq "sổ chỉ còn đường dẫn đang tồn tại" "$(<"$T/state/ledger.tsv")" "file	$LIVE_FILE"
expect_status "bản sao trước khi sửa giống bản gốc" 0 \
  zsh -c "diff -q '$T/original/options/recentProjects.xml' '$T/backup/options/recentProjects.xml' && diff -q '$T/original/workspace/GONE.xml' '$T/backup/workspace/GONE.xml'"

log_step "Chạy lại"
prune > "$T/again.out"
expect_status "lần hai không còn gì để gỡ" 0 grep -q $'^summary\tremoved 0\tskipped 0$' "$T/again.out"

log_step "Phần tử chung dòng"
cp -p "$T/original/options/trusted-paths.xml" "$S/options/trusted-paths.xml"
sed -i '' "s|<entry key=\"$GONE_PROJECT\" value=\"true\" />|<entry key=\"$GONE_PROJECT\" value=\"true\" /><entry key=\"x\" value=\"true\" />|" "$S/options/trusted-paths.xml"
cp -p "$S/options/trusted-paths.xml" "$T/shared-line.xml"
prune > "$T/shared.out"; rc=$?
expect_eq "mã thoát 1, file được báo là không sửa" "$rc" 1
expect_same_file "file giữ nguyên từng byte" "$T/shared-line.xml" "$S/options/trusted-paths.xml"

test_done
