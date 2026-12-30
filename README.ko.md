<p align="center"><img src="docs/app-icon.png" width="128" alt=""></p>

# CalBar

맥 메뉴바에서 한 달 일정과 다음 일정을 보여주고, 위젯도 있습니다. 맥 기본 캘린더의
일정을 읽기만 하고 바꾸지 않습니다.

[English](README.md)

<p align="center"><img src="docs/menubar.png" width="360" alt="CalBar 패널"></p>

## 기능

- **메뉴바**: 월, 일, 요일을 각각 한국어, 영어, 일본어로, 원하는 순서로 보여줍니다.
  아이콘만 띄울 수도 있습니다. 일정이 있는 날은 배경이 채워지고 글자가 뚫려 보입니다.
- **다음 일정**: 다음 일정과 남은 시간을 며칠, 몇 시간, 몇 분까지 보여줍니다.
- **달력**: 종일 일정은 선, 시간이 있는 일정은 점으로, 캘린더 색에 맞춰 표시합니다.
  네 개부터는 세 번째 점이 길어집니다.
- **이동**: 두 손가락으로 위아래로 밀거나 마우스 휠을 돌려 달을 넘깁니다. 연도나 월을
  누르면 바로 고를 수 있습니다.
- **일정 목록**: 오늘과 앞으로 3일의 일정입니다. 날짜에 포인터를 올리면 그날 일정이
  나오고, 누르면 캘린더 앱에서 그날이 열립니다.
- **위젯**: 작은 것, 중간 것, 큰 것이 있습니다.
- **캘린더 선택**: Settings에서 보여줄 캘린더를 고릅니다.
- **단축키**: Settings에서 정하면 키보드로 패널을 엽니다.

## 설치

애플 실리콘 맥, macOS 14 Sonoma 이상이 필요합니다.

Command Line Tools(`xcode-select --install`)나 Xcode가 필요하고, Swift 6 이상이어야
합니다.

```sh
git clone https://github.com/m0joonKim/CalBar.git
cd CalBar
scripts/build-app.sh
rm -rf /Applications/CalBar.app   # 예전 버전이 있으면
mv dist/CalBar.app /Applications/
open /Applications/CalBar.app
```

물어볼 때 캘린더 접근을 허용하세요. 날짜를 처음 누르면 캘린더 앱에서 그날을 열기 위해
캘린더 제어 권한도 물어봅니다.

날짜를 CalBar에 맡기려면 시스템 설정에서 맥 시계의 날짜를 끄세요. 시계와 제어 센터는
macOS가 맨 오른쪽에 고정하므로 CalBar를 시간 바로 옆에 둘 수는 없습니다.

## 동작 방식

일정은 EventKit으로 읽습니다. iCloud, 구글 등 캘린더 앱에 연결된 계정이 모두 나옵니다.
CalBar가 직접 인터넷으로 보내는 것은 없습니다. 일정이나 날짜가 바뀔 때 다시 읽고,
시계는 패널이 열려 있는 동안만 따라갑니다.

앱은 임시 서명이며 번들 식별자로만 구분됩니다. 업데이트해도 캘린더 권한이 유지되게
하기 위해서입니다. 같은 식별자를 쓰는 다른 앱은 CalBar로 취급됩니다.

## Claude Code로 만들었습니다

CalBar는 [Claude Code](https://claude.com/claude-code)로 작성했습니다.

## 라이선스

[MIT](LICENSE)
