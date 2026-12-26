/**
 * 自建 Mock 接口服务（课程允许的 Mock 后端）
 * 运行方式：
 *   node server.js
 * 模拟器访问： http://10.0.2.2:3000/api/word?w=abandon
 * 真机/宿主机： http://<本机局域网IP>:3000/api/word?w=abandon（在 App 设置页修改接口地址）
 */
const http = require('http');
const url = require('url');

const PORT = 3000;

const DICT = {
  abandon: {
    id: 1, word: 'abandon', phoneticUK: '/əˈbændən/', phoneticUS: '/əˈbændən/', pos: 'v.',
    trans: '放弃；抛弃；遗弃', enDef: 'to leave somebody or something and never return',
    example: 'They had to abandon the car in the snow.', exampleCn: '他们不得不把车丢弃在雪地里。',
    tags: ['CET4', '高频'], level: 2
  },
  ability: {
    id: 2, word: 'ability', phoneticUK: '/əˈbɪləti/', phoneticUS: '/əˈbɪləti/', pos: 'n.',
    trans: '能力；才能', enDef: 'the fact of being able to do something',
    example: 'She has the ability to solve complex problems.', exampleCn: '她有解决复杂问题的能力。',
    tags: ['CET4'], level: 1
  },
  harmony: {
    id: 31, word: 'harmony', phoneticUK: '/ˈhɑːməni/', phoneticUS: '/ˈhɑːrməni/', pos: 'n.',
    trans: '和谐；融洽；和声', enDef: 'a state of peaceful existence together',
    example: 'Students live in harmony with each other.', exampleCn: '同学们相处融洽。',
    tags: ['CET4'], level: 1
  },
  efficient: {
    id: 28, word: 'efficient', phoneticUK: '/ɪˈfɪʃnt/', phoneticUS: '/ɪˈfɪʃnt/', pos: 'adj.',
    trans: '高效的；有效率的', enDef: 'doing something well without wasting time',
    example: 'Spaced repetition is an efficient way to memorize words.',
    exampleCn: '间隔重复是记单词的高效方法。', tags: ['CET4', '高频'], level: 2
  },
  dictionary: {
    id: 27, word: 'dictionary', phoneticUK: '/ˈdɪkʃənri/', phoneticUS: '/ˈdɪkʃəneri/', pos: 'n.',
    trans: '词典；字典', enDef: 'a book or app that lists words and their meanings',
    example: 'I look up new words in the dictionary.', exampleCn: '我用词典查生词。',
    tags: ['CET4', '基础'], level: 1
  },
  turtle: {
    id: 187, word: 'turtle', phoneticUK: '/ˈtɜːtl/', phoneticUS: '/ˈtɜːrtl/', pos: 'n.',
    trans: '乌龟；海龟', enDef: 'a reptile with a hard shell',
    example: 'The little turtle swims slowly.', exampleCn: '小乌龟慢慢地游着。',
    tags: ['基础'], level: 1
  },
  tortoise: {
    id: 188, word: 'tortoise', phoneticUK: '/ˈtɔːtəs/', phoneticUS: '/ˈtɔːrtəs/', pos: 'n.',
    trans: '乌龟；陆龟', enDef: 'a slow animal with a hard shell',
    example: 'A tortoise can live for many years.', exampleCn: '乌龟可以活很多年。',
    tags: ['基础'], level: 2
  },
  strong: {
    id: 16, word: 'strong', phoneticUK: '/strɒŋ/', phoneticUS: '/strɔːŋ/', pos: 'adj.',
    trans: '强壮的；坚强的；强烈的', enDef: 'having great physical power or strong will',
    example: 'She stayed strong during the difficult time.', exampleCn: '在那段艰难的日子里她一直很坚强。',
    tags: ['CET4', '高频'], level: 1
  },
  practice: {
    id: 80, word: 'practice', phoneticUK: '/ˈpræktɪs/', phoneticUS: '/ˈpræktɪs/', pos: 'n. / v.',
    trans: '练习；实践', enDef: 'to do something regularly to improve your skill',
    example: 'Practice makes perfect.', exampleCn: '熟能生巧。',
    tags: ['CET4', '高频'], level: 1
  },
  phenomenon: {
    id: 310, word: 'phenomenon', phoneticUK: '/fəˈnɒmɪnən/', phoneticUS: '/fəˈnɑːmɪnən/', pos: 'n.',
    trans: '现象；非凡的人或事', enDef: 'a fact or event that exists',
    example: 'This social phenomenon deserves our attention.', exampleCn: '这一社会现象值得我们关注。',
    tags: ['CET6', '雅思', '托福', '考研'], level: 3
  }
};

function sendJson(res, code, payload) {
  const body = JSON.stringify(payload);
  res.writeHead(code, {
    'Content-Type': 'application/json; charset=utf-8',
    'Content-Length': Buffer.byteLength(body),
    'Access-Control-Allow-Origin': '*'
  });
  res.end(body);
}

const server = http.createServer((req, res) => {
  const parsed = url.parse(req.url, true);
  console.log(`[mock] ${req.method} ${parsed.pathname}${parsed.search || ''}`);

  if (parsed.pathname === '/api/word') {
    const word = String(parsed.query.w || '').trim().toLowerCase();
    if (!word) {
      return sendJson(res, 400, { code: 400, msg: '缺少参数 w', data: null });
    }
    const item = DICT[word];
    if (!item) {
      return sendJson(res, 200, { code: 404, msg: '词库未收录', data: null });
    }
    // 模拟网络耗时，便于演示「加载中」状态
    return setTimeout(() => sendJson(res, 200, { code: 0, msg: 'ok', data: item }), 180);
  }

  if (parsed.pathname === '/api/health') {
    return sendJson(res, 200, { code: 0, msg: 'ok', data: { status: 'running', words: Object.keys(DICT).length } });
  }

  sendJson(res, 404, { code: 404, msg: '接口不存在', data: null });
});

server.listen(PORT, () => {
  console.log(`Mock 接口已启动: http://localhost:${PORT}/api/word?w=abandon`);
  console.log(`模拟器访问地址: http://10.0.2.2:${PORT}/api/word?w=abandon`);
});
