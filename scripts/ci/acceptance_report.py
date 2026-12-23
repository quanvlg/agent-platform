#!/usr/bin/env python3
"""Đọc báo cáo JUnit và đối chiếu từng AC của SPEC (docs/CONTRACTS.md §2, §3).

Dùng: acceptance_report.py <spec.md | - để đọc SPEC từ stdin> <báo cáo>...
  <báo cáo> là <junit.xml>, hoặc --vitest|--pytest <junit.xml> <các file test, mỗi dòng một đường dẫn>.
  Dạng sau còn đòi báo cáo có đúng các file đó: file nào cũng có test đã chạy, không có test của file khác.
Thoát 0 đạt, 1 không đạt (mỗi lý do một dòng trên stderr), 2 sai tham số.

XML do code không tin cậy tạo ra: từ chối DOCTYPE, làm sạch chuỗi trước khi in.
Chỉ dùng thư viện chuẩn (ADR-008).
"""
import re
import sys
import unicodedata
import xml.etree.ElementTree as ET
from xml.parsers import expat

AC_LINE = re.compile(r"- \[[ xX]\] \*\*AC([0-9]+)\*\*")
# Dòng trông như AC: có checkbox, hoặc bắt đầu bằng AC<số> sau dấu danh sách, trích dẫn, tiêu đề, in đậm.
AC_LIKE = re.compile(r"\s*(?:(?:[-*+>]|#+|[0-9]+[.)])\s*)*(?:\[[\sxX]*\](?!\()|[*_`\s]*AC[\s_-]*[0-9])", re.IGNORECASE)
# Số AC phải hết hẳn, để AC10 không khớp AC1.
TEST_NAMES = (re.compile(r"AC([0-9]+)(?![0-9A-Za-z_])"), re.compile(r"test_ac([0-9]+)(?![0-9A-Za-z])"))


class Rejected(Exception):
    pass


def clean(text):
    """Một dòng, không ký tự điều khiển, không tạo được lệnh `::` hay `##[` của Actions."""
    text = "".join(" " if unicodedata.category(c)[0] == "C" or c in "\u2028\u2029" else c for c in text)
    text = re.sub(r":(?=:)", ": ", text).replace("##[", "## [")
    return text[:200]


def ac_section(lines):
    """Các dòng (số dòng, nội dung) trong mục Acceptance criteria."""
    inside = False
    for number, line in enumerate(lines, 1):
        if line.startswith("## "):
            inside = line[3:].strip() == "Acceptance criteria"
        elif inside:
            yield number, line


def read_acs(lines):
    """Danh sách (số AC, phần còn lại của dòng) theo thứ tự. publish.sh dùng chung để lập bảng trong PR."""
    found = [(AC_LINE.match(line), line) for _, line in ac_section(lines)]
    return [(match.group(1), line[match.end():]) for match, line in found if match]


def malformed_acs(lines):
    """Các dòng trông như AC mà sai mẫu: người duyệt tưởng là AC nhưng không ai chấm."""
    return [(n, line) for n, line in ac_section(lines) if AC_LIKE.match(line) and not AC_LINE.match(line)]


def read_spec(path):
    """Trả về (status, danh sách số AC theo thứ tự, danh sách dòng AC sai mẫu)."""
    with open(0 if path == "-" else path, encoding="utf-8") as f:
        lines = f.read().split("\n")
    status = ""
    if lines and lines[0].rstrip() == "---":
        for line in lines[1:]:
            if line.rstrip() == "---":
                break
            words = line.split()
            if len(words) > 1 and words[0] == "status:":
                status = words[1]
                break
    return status, [number for number, _ in read_acs(lines)], malformed_acs(lines)


def forbid_doctype(*_):
    raise Rejected("có DOCTYPE, bị từ chối")


def parse_xml(path):
    with open(path, "rb") as f:
        data = f.read()
    # ENTITY chỉ khai báo được trong DOCTYPE, nên chặn DOCTYPE là đủ cho cả hai.
    check = expat.ParserCreate()
    check.StartDoctypeDeclHandler = forbid_doctype
    check.Parse(data, True)
    return ET.fromstring(data)


def classify(case):
    failures = case.findall("failure")
    if case.find("error") is not None:
        return "error"
    for failure in failures:
        kind = failure.get("type")
        if kind is None:
            if not failure.get("message", "").startswith(("AssertionError", "assert ")):
                return "error"
        elif kind != "AssertionError":
            return "error"
    if case.find("skipped") is not None:
        return "skip"
    return "assert" if failures else "pass"


def read_cases(path):
    """Trả về danh sách (tên test, loại, classname). Ném Rejected nếu file không dùng được."""
    try:
        root = parse_xml(path)
    except OSError:
        raise Rejected("không đọc được")
    except (ET.ParseError, expat.ExpatError, ValueError, LookupError):
        raise Rejected("XML hỏng")
    if root.tag not in ("testsuites", "testsuite"):
        raise Rejected("không phải báo cáo JUnit")
    for element in root.iter():
        if element.tag != "testcase" and (element.find("error") is not None or element.find("failure") is not None):
            raise Rejected("có lỗi nằm ngoài testcase")
    cases = [(c.get("name", ""), classify(c), c.get("classname", "")) for c in root.iter("testcase")]
    if not cases:
        raise Rejected("không có test nào")
    return cases


def ac_of(name):
    for pattern in TEST_NAMES:
        found = pattern.match(name)
        if found:
            return found.group(1)
    return None


def match_files(tool, files, cases):
    """So file trên đĩa với classname trong báo cáo, trả về các lý do không đạt. Khớp mơ hồ là không đạt.

    Vitest: classname là đường dẫn file. pytest: đường dẫn đổi / thành ., bỏ .py, có thể thêm .TênClass;
    khi import hỏng thì classname trống và name là đường dẫn đó.
    """
    reasons, seen = [], set()
    for name, _, classname in cases:
        where = classname or name
        if tool == "--vitest":
            found = [f for f in files if where == f]
        else:
            found = [f for f in files if (where + ".").startswith(f[: -len(".py")].replace("/", ".") + ".")]
        if len(found) == 1:
            seen.add(found[0])
        elif found:
            reasons.append("classname khớp nhiều file: " + clean(where))
        else:
            reasons.append("test không thuộc file nào của id này: " + (clean(where) or "(không có tên)"))
    reasons.extend("không được chạy hoặc không có test: " + clean(f) for f in files if f not in seen)
    return list(dict.fromkeys(reasons))


def evaluate(spec_path, reports):
    """reports: danh sách (--vitest | --pytest | None, đường dẫn XML, danh sách file test)."""
    reasons = []
    try:
        status, acs, malformed = read_spec(spec_path)
    except (OSError, UnicodeError):
        return ["SPEC không đọc được: " + clean(spec_path)]
    if status not in ("approved", "done"):
        reasons.append("SPEC: status không hợp lệ '%s' (cần approved|done)" % clean(status))
    for number, line in malformed:
        reasons.append("SPEC dòng %d: sai mẫu, cần '- [ ] **AC1**: ...' ở đầu dòng: %s" % (number, clean(line.strip())))
    if not acs:
        reasons.append("SPEC: không có AC nào trong mục Acceptance criteria")
    for ac in sorted(set(acs), key=int):
        if acs.count(ac) > 1:
            reasons.append("AC%s: khai báo trùng trong SPEC" % ac)

    tests = []
    for tool, path, files in reports:
        cases = []
        try:
            cases = read_cases(path)
        except Rejected as why:
            reasons.append("%s: %s" % (clean(path), why))
        tests.extend(cases)
        if tool:
            reasons.extend(match_files(tool, files, cases))

    by_ac = {}
    for name, kind, _ in tests:
        ac = ac_of(name)
        label = "AC%s" % clean(ac) if ac else "test không gắn AC"
        by_ac.setdefault(ac, []).append(kind)
        line = "%s: %s (%s)" % (label, clean(name), kind)
        if status == "approved":
            if kind in ("error", "skip"):
                reasons.append(line + " không được phép khi approved")
            elif ac is None:
                reasons.append(line + " phải bắt đầu bằng mã AC")
            elif ac not in acs:
                reasons.append(line + " nhưng AC này không có trong SPEC")
        elif status == "done" and kind != "pass":
            reasons.append(line + " phải pass khi done")

    for ac in dict.fromkeys(acs):
        if ac not in by_ac:
            reasons.append("AC%s: không có test" % ac)
        elif status == "approved" and "assert" not in by_ac[ac]:
            reasons.append("AC%s: không có test nào đỏ kiểu assert" % ac)
    return reasons


def main(argv):
    # Không phụ thuộc locale của máy chạy.
    sys.stderr.reconfigure(encoding="utf-8", errors="backslashreplace")
    reports, rest = [], argv[1:]
    while rest:
        if rest[0] not in ("--vitest", "--pytest"):
            reports.append((None, rest.pop(0), []))
        elif len(rest) >= 3:
            reports.append((rest[0], rest[1], rest[2].splitlines()))
            rest = rest[3:]
        else:
            reports = []
            break
    if not reports:
        print("Dùng: acceptance_report.py <spec.md | -> <junit.xml | --vitest|--pytest junit.xml files>...", file=sys.stderr)
        return 2
    reasons = evaluate(argv[0], reports)
    for reason in reasons:
        print(reason, file=sys.stderr)
    return 1 if reasons else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
