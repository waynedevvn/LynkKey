#!/bin/zsh
# Offline test of scripts/selftest/typing/SystemCorrection.swift, which tells a word macOS changed
# after the input method typed it (automatic spelling correction, capitalization at a sentence
# start) from a word the input method got wrong.
# Side effects: builds
#
# Usage: scripts/tests/system-correction-tests.sh
#
# Cases: macOS changes seen in real apps (Compatibility.md 6.1 and the "Coffee" of the source-switch
# regression case), capitalization at each kind of sentence start; wrong outputs the regression
# suite has read back from Lynk Key, which must stay wrong; a mix of both; equal texts; a change in white
# space; a wrong call. The Vietnamese cases need macOS's Vietnamese spelling dictionary, and the
# "coffee" case a machine that marks the word and guesses "Coffee"; each is skipped, with a note,
# where the machine lacks it.
#
# Exit status: 0 every case passed; 1 at least one failed; 2 the tool did not build.
set -uo pipefail
ROOT=${0:A:h:h:h}
source $ROOT/scripts/lib/log.sh
source $ROOT/scripts/lib/swift-tool.sh
source $ROOT/scripts/lib/test.sh
[[ ${1:-} == (-h|--help) ]] && { log_usage $0; exit 0; }

SC=$(lynkkey_swift_tool system-correction $ROOT/scripts/selftest/typing/SystemCorrection.swift) || exit 2
LANGS=(${(f)"$($SC --languages)"})

system() { expect_status "macOS sửa: $1" 0 $SC "$2" "$3"; }
not_system() { expect_status "không phải macOS sửa: $1" 1 $SC "$2" "$3"; }

# Capitalization needs no dictionary.
system "chữ đầu văn bản" "hôm nay trời đẹp quá" "Hôm nay trời đẹp quá"
system "sau dấu chấm" "Vui lắm. chúc mừng" "Vui lắm. Chúc mừng"
system "sau xuống dòng" $'Hôm nay vui lắm\nchúc mừng' $'Hôm nay vui lắm\nChúc mừng'
not_system "viết hoa giữa câu" "Hôm nay trời đẹp quá" "Hôm nay Trời đẹp quá"

# macOS changes "coffee" in a Vietnamese sentence only where it marks the word and guesses
# "Coffee" first; that depends on the machine's spelling languages and their order.
COFFEE=$($SC --misspelled "Tôi thích coffee và bánh mì" | grep $'^coffee\t')
if [[ $COFFEE == *:Coffee* ]]; then
  system "coffee thành Coffee giữa câu tiếng Việt" "Tôi thích coffee và bánh mì" "Tôi thích Coffee và bánh mì"
else
  log_detail "bỏ qua ca coffee: máy này không đánh dấu coffee rồi gợi ý Coffee (${COFFEE:-không đánh dấu})"
fi
if (( ${LANGS[(Ie)vi]} )); then
  system "đi thành dì" "Hôm nay mình đi chơi" "Hôm nay mình dì chơi"
  system "cat thành cắt" "Bé xây lâu đài cat" "Bé xây lâu đài cắt"
  # Wrong outputs Lynk Key has given in the regression suite (Compatibility.md 5.2, 5.8;
  # TypingTestAppReuse.md 4.1): words macOS leaves alone, so none may pass as a system change.
  not_system "mất chữ đầu sau ⌘A" "Chúc mừng" "húc mừng"
  not_system "mất hai chữ đầu sau ⌘A" "Chúc mừng" "úc mừng"
  not_system "từ còn một chữ" "Hôm nay trời đẹp quá" "Hôm nay trời đ quá"
  not_system "dấu đặt sai chỗ" "Hôm nay trời đẹp quá" "Hôm nay trời đẹp qáa"
  not_system "dấu mũ thừa" "Bạn thật tuyệt" "Bạn thật tuyeệt"
  not_system "một từ tách thành hai" "Mẹ nấu cháo ngon" "Mẹ na áu cháo ngon"
  not_system "từ thật khác nghĩa" "Chúc mừng" "Phúc mừng"
  not_system "macOS sửa một từ, Lynk Key sai một từ" "Tôi thích coffee và bánh mì" "Tôi thích Coffee và bnh mì"
else
  log_detail "bỏ qua ca tiếng Việt: máy không có từ điển chính tả vi"
fi

not_system "hai chữ bằng nhau" "Chúc mừng" "Chúc mừng"
not_system "khoảng trắng khác" "Chúc mừng" "Chúc  mừng"
expect_status "gọi sai" 2 $SC "chỉ một tham số"

test_done
