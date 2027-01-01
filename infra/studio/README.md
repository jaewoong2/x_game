# 방송 콘텐츠 배포

테레비트의 음향실, 자막실, 컷인실, 제작실 리믹스가 [CloudFront의 방별 목록](https://d23bt333u9ioce.cloudfront.net/studio/v1/b7c9624462b90ed5d8f491d53c9d23858153822a2513400bb4a37d897f540de1.json)과 그림·음원을 사용한다. 링크는 2027-01-01 모바일 음향실 목록이다. [설치 과정과 용량 측정](../../docs/hanip/CONTENT-DELIVERY.md)에 게임 동작을 정리했다.

## 환경

저장소 루트에서 실행한다. AWS CLI의 `woongs_full` 프로필과 서울 리전, Terraform 1.10 이상 2 미만, Python 3, boto3, Godot 4.8이 필요하다. 검증한 조합은 Terraform 1.15.8, Python 3.13, boto3 1.36.16이다. 키나 세션 토큰을 프로젝트에 저장하지 않는다.

```sh
./infra/studio/tf.sh init
./infra/studio/tf.sh fmt -check
./infra/studio/tf.sh validate
./infra/studio/tf.sh plan
./infra/studio/tf.sh output -json delivery
```

최초 구축 때 [상태 버킷](state.tf)을 로컬 상태로 먼저 만든 뒤 S3로 이전했다. 기존 환경에서는 위의 `init`으로 연결한다. 버전 관리·암호화·공개 차단을 켠 전용 버킷의 `studio/terraform.tfstate`와 S3 잠금 파일을 쓴다. 두 버킷 모두 삭제 방지를 설정했다. 인프라를 수정할 때만 아래 두 명령을 순서대로 실행하고 적용 전 계획과 계정을 확인한다. 계획 파일은 이 디렉터리에 생성된다.

```sh
./infra/studio/tf.sh plan -out=studio.tfplan
./infra/studio/tf.sh apply studio.tfplan
```

## 경량판 발행

같은 Terraform 환경과 버킷을 쓴다. `--lite`를 지정하면 제작실 외에 정규 방송 무대 8장과 음원 9곡, 도전 편성 16곡, 오락실 그림 5장과 음원 4곡을 분리한다. 정규 방송·도전 편성·오락실은 앱에 포함된 해시 목록을 사용한다. 오락실 파일 9개를 추가하고 기존 59개를 재사용했다. 두 플랫폼의 그림을 합산한 S3 배포 대상은 68개, 77,882,686바이트다.

Godot 임포트를 마친 뒤 아래 명령으로 검사한다. 매번 새로운 출력 폴더를 사용한다. 처음 두 명령은 로컬 검사와 원격 대상 조회용이다. `--verify`는 이미 올린 파일을 검사하고 모바일 프로젝트를 만든다.

```sh
python3 scripts/studio_delivery.py test --lite
python3 scripts/publish_studio.py --lite
python3 scripts/publish_studio.py --lite --verify --out build/studio/lite-arcade
./scripts/run-godot.command --headless --path "$PWD/build/studio/lite-arcade" --export-pack Android "$PWD/build/studio/lite-arcade-Android.pck"
./scripts/run-godot.command --headless --path "$PWD/build/studio/lite-arcade" --export-pack iOS "$PWD/build/studio/lite-arcade-iOS.pck"
```

새 콘텐츠를 발행하려면 위의 `--verify`를 `--publish`로 바꾼다. 로컬 게임 검사를 통과하면 새 해시만 올린다. CDN에서 모든 파일의 체크섬을 확인하고 게임으로 모든 콘텐츠를 설치할 때 53회, 오프라인 재시작 때 0회 요청을 확인한 뒤 모바일 사본을 만든다. 데스크톱에서 미리 보려면 `python3 scripts/studio_delivery.py preview --lite`를 사용한다.

오락실 설치를 내보낸 팩에서도 확인할 수 있다. 각 명령은 임시 캐시로 시작해 CloudFront에서 9개를 받고 같은 캐시로 오프라인 검사를 반복한다. 개발 폴더의 원본이 섞이지 않도록 빈 폴더를 실행 경로로 지정한다.

```sh
python3 scripts/studio_delivery.py test --pack build/studio/lite-arcade-Android.pck
python3 scripts/studio_delivery.py test --pack build/studio/lite-arcade-iOS.pck
```

## 제작실만 분리하는 빌드

Godot에서 원본 프로젝트 임포트를 끝낸 뒤 실행한다. 기본 명령은 대상 수와 재사용 여부만 출력한다. `--publish`는 S3에 새 파일을 올린다. `--verify`는 S3에 쓰지 않고 같은 검사를 반복한다. `--out`은 매번 새 폴더를 지정한다.

```sh
python3 scripts/studio_delivery.py test
python3 scripts/publish_studio.py
python3 scripts/publish_studio.py --publish --out build/studio/mobile
python3 scripts/publish_studio.py --verify
```

1. [발행 도구](../../scripts/publish_studio.py)가 Terraform 출력과 AWS 계정을 대조한다. 임시 분리 사본으로 먼저 네 방을 설치한다.
2. 그림 세 장의 S3TC·ETC2 두 형식과 공용 OGG 네 개, 방별 JSON 여덟 개만 올린다. 목록은 마지막에 올린다. 첫 배포는 총 18개, 16,692,893바이트였다. 앱 소스·저장 기록·전체 목록·상태 파일은 업로드 대상에서 제외한다.
3. SHA-256 파일명과 1년 캐시를 사용한다. 이미 있는 키는 길이·체크섬·콘텐츠 유형·캐시 설정이 맞아야 재사용한다. 충돌이나 중단이 생기면 원인을 확인하고 같은 명령을 다시 실행한다.
4. CloudFront로 모든 파일을 받아 해시와 캐시 헤더를 확인한다. 데스크톱 Godot으로 처음 설치할 때 11회, 같은 캐시에서 오프라인으로 다시 열 때 0회를 확인한 뒤에만 모바일 사본을 저장한다.

### 제작실 분리판 모바일 데이터 팩

```sh
./scripts/run-godot.command --headless --path "$PWD/build/studio/mobile" --export-pack Android "$PWD/build/studio/hanip-Android.pck"
./scripts/run-godot.command --headless --path "$PWD/build/studio/mobile" --export-pack iOS "$PWD/build/studio/hanip-iOS.pck"
```

원본 프로젝트는 계속 10편을 내장한다. 모바일 사본에는 ETC2 해시 목록과 CDN 주소가 들어간다. Android 사본에는 인터넷 권한도 켠다. PCK는 게임 데이터 팩이다. 스토어 제출 전 휴대폰에서 첫 설치, 취소·재시도, 비행기 모드 재실행과 터치 지연을 확인한다.

## 접근과 복구

[배포 설정](delivery.tf)은 비공개 S3에서 해당 CloudFront 배포에만 `studio/v1/*` 읽기를 허용한다. CloudFront HTTPS URL을 아는 사람은 로그인 없이 읽을 수 있다. 유료·비공개 자료나 개인정보를 넣지 않는다. S3 저장·요청과 CDN 전송에 따라 비용이 발생할 수 있다.

버전을 바꿀 때 이전 키를 삭제하거나 일괄 무효화하지 않는다. 앱이 방별 해시를 고정하므로 문제가 생기면 이전 버전의 채보·음높이 표와 목록을 함께 포함한 앱을 다시 빌드한다. 기기는 첫 선택 설치 대상 확인 때 현재·직전 목록에서 참조하는 파일을 보호하고 더 오래된 목록의 전용 파일과 미완료 다운로드를 정리한다.
