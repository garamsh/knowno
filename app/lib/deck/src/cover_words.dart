// Written by tools/brand/generate.mjs from tools/brand/covers/; run make brand
// after changing one.
// dart format off
part of 'cover.dart';

/// The pictures a note's cover can hold, each stored under its [key].
enum Cover {
  abacus('abacus'),
  acorn('acorn'),
  answerSheet('answer-sheet'),
  bundle('bundle'),
  camel('camel'),
  candle('candle'),
  coinPurse('coin-purse'),
  combPot('comb-pot'),
  daruma('daruma'),
  eraser('eraser'),
  fan('fan'),
  inkstone('inkstone'),
  janggu('janggu'),
  lantern('lantern'),
  lighthouse('lighthouse'),
  mitten('mitten'),
  mortar('mortar'),
  mushroom('mushroom'),
  oldMonitor('old-monitor'),
  peas('peas'),
  radish('radish'),
  shell('shell'),
  snail('snail'),
  stamp('stamp'),
  teapot('teapot'),
  wordCards('word-cards'),
  yoyo('yoyo');

  const Cover(this.key);

  final String key;
}

/// The covers of a note nothing is known of.
const _unknownCovers = [
  Cover.acorn,
  Cover.mushroom,
  Cover.radish,
  Cover.shell,
  Cover.mitten,
  Cover.snail,
];

/// The words of a name that is no study note's.
const _never = [
  '전화번호',
  '연락처',
  '주소록',
  '비밀번호',
  '계좌',
  '예약',
  '학원',
  '유치원',
  '레시피',
  '요금',
  '생일',
  '선생님',
  '친구',
  '게임',
  '드라마',
  '음악회',
  '감상실',
  '맛집',
  '호텔',
  '사진',
  '가방',
  '고장',
  '시간표',
  '준비물',
  '명단',
  '짓기',
  '치료',
  '가는 길',
  '등산',
  '영수증',
  '가계부',
  '일기',
  '주문',
  '택배',
  '이사 ',
  '과외',
  '사무소',
  '운세',
  '일정',
  '재생목록',
  '가격',
  '부품',
  '냄새',
];

/// The words of a note's name that choose each cover.
const _coverWords = <Cover, _Words>{
  Cover.teapot: _Words(words: ['영어', '영단어', '영숙어', '영문법', '토익', '토플', '텝스', '오픽', '아이엘츠', ' english ', ' toeic', ' toefl', ' teps ', ' ielts', ' opic ', ' phrasal verb', ' idioms '], ),
  Cover.daruma: _Words(words: ['일본어', '일어', '히라가나', '가타카나', '카타카나', ' jlpt', ' jpt ', ' japanese '], not: ['일어나', '일어서', '일어난', '일어날', '독일어', '생일어'], ),
  Cover.lantern: _Words(words: ['중국어', '병음', ' hsk', '신hsk', ' chinese '], ),
  Cover.wordCards: _Words(words: ['외국어', '프랑스어', '불어', '독일어', '독어', '스페인어', '서반아어', '이탈리아어', '포르투갈어', '러시아어', '노어', '베트남어', '태국어', '인도네시아어', '아랍어', '터키어', '튀르키예어', '라틴어', '몽골어', '히브리어', ' delf', ' dele ', ' french ', ' spanish ', ' german '], not: ['구독어', '불어나', '불어오', '불어난'], ),
  Cover.fan: _Words(words: ['국어', '순우리말', '우리말', '한국어', ' topik', '문학', '현대시', '고전시가', '고전소설', '현대소설'], not: ['중국어', '외국어', '국어사전', '천문학', '인문학'], ),
  Cover.eraser: _Words(words: ['맞춤법', '띄어쓰기', '표준어', '외래어 표기법'], ),
  Cover.inkstone: _Words(words: ['한자', '한문', '사자성어', '고사성어', '천자문'], not: ['한자리', '일본어 한자', '한자동맹'], ),
  Cover.combPot: _Words(words: ['한국사', '국사', '한능검', '조선 왕', '조선왕', '조선시대', '조선 시대', '고려시대', '고려 시대', '삼국시대', '삼국 시대', '근현대사', '독립운동'], not: ['중국사', '외국사', '영국사', '미국사', '한국사회', '한국사람', '국사무', '국사발'], ),
  Cover.camel: _Words(words: ['세계사', '서양사', '동양사', '동아시아사', '중국사', '로마사', '유럽사', '세계대전', '세계 대전', '프랑스 혁명', '프랑스혁명'], not: ['중국사람', '중국사회', '세계사람'], ),
  Cover.lighthouse: _Words(words: ['지리', '세계의 수도', '나라 수도', '나라의 수도', '나라별 수도', '나라와 수도', '국가 수도', '수도 이름', '수도 외우기', '국기', '산맥'], not: ['지리산', '국기원', '국기에', '외국기', '한국기', '미국기', '중국기', '가지리', '마지리', '뒤지리', '지리는'], ),
  Cover.coinPurse: _Words(words: ['경제', '경영학', '회계', '재무관리', '재무제표', '주식 용어', '주식용어', '마케팅', ' 사회 '], not: ['경제적', '경제인'], ),
  Cover.peas: _Words(words: ['생물', '생명과학', '생명 과학', '세포 소기관', '세포소기관', '광합성', '유전학', '식물 이름', '동물 이름'], not: ['미생물 제거', '생물처럼', '생물적'], ),
  Cover.candle: _Words(words: ['화학', '원소 기호', '원소기호', '원소주기율', '주기율표', '이온식', '분자식'], not: ['문화학', '영화학', '석유화학 주식', '화학조미료'], ),
  Cover.yoyo: _Words(words: ['물리', '전자기학', '열역학', '양자역학', '고전역학', '지구과학', '지구 과학', '지질시대', '지질 시대', '별자리', '태양계', '천문학'], not: ['물리적', '물리치', '건물리', '물리는', '물리다'], ),
  Cover.abacus: _Words(words: ['수학', '미적분', '삼각함수', '확률과 통계', '확률과통계', '구구단', '방정식', '선형대수', '통계학', '기하학', ' 기하 ', '기하와 벡터', ' 수1 ', ' 수2 ', ' math '], not: ['수학여행', '수학 여행', '화학 방정식', '수학적'], ),
  Cover.mortar: _Words(words: ['해부학', '의학', '간호', '약리학', '생리학', '병리학', '뼈 이름', '근육 이름'], not: ['주의학', '정의학', '창의학', '강의학'], ),
  Cover.stamp: _Words(words: ['민법', '형법', '헌법', '상법', '행정법', '소송법', '근로기준법', '법학', '법률', '판례'], not: ['용법학', '방법학', '문법학'], ),
  Cover.oldMonitor: _Words(words: ['엑셀', '정보처리', '정처기', '컴활', '컴퓨터', '파이썬', ' 자바 ', '자바스크립트', '리눅스', '알고리즘', '운영체제', '자료구조', '자료 구조', 'c언어', '프로그래밍', '코딩', ' sql', ' python ', ' java ', ' javascript ', ' typescript ', ' linux ', ' git ', ' react ', ' aws '], not: ['엑셀런트', '컴퓨터 수리'], ),
  Cover.janggu: _Words(words: ['음악', '계이름', '기타 코드', '기타코드', '피아노', '작곡가', '화성학', '미술', '화가와 작품'], ),
  Cover.bundle: _Words(words: ['여행 일본어', '여행 영어', '여행 중국어', '여행 스페인어', '여행 프랑스어', '여행 베트남어', '여행 태국어'], weak: ['여행 회화', '여행'], not: ['수학여행', '수학 여행'], ),
  Cover.answerSheet: _Words(weak: ['운전면허', '공인중개사', '자격증', '기사 필기', '기사 실기', '전기기사', '설비기사', '중간고사', '기말고사', '공무원 시험', ' 수능 '], ),
};

/// The cover that means what an icon chosen before the covers did.
const _iconCovers = {
  'languages': Cover.wordCards,
  'book': Cover.fan,
  'landmark': Cover.camel,
  'globe': Cover.lighthouse,
  'briefcase': Cover.coinPurse,
  'flask': Cover.candle,
  'calculator': Cover.abacus,
  'code': Cover.oldMonitor,
  'music': Cover.janggu,
  'palette': Cover.janggu,
};

/// The cover of a subject chosen when publishing, where one says it.
const _subjectCovers = {
  'english': Cover.teapot,
  'other_language': Cover.wordCards,
  'korean': Cover.fan,
};
