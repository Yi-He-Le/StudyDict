/**
 * 本地词库与 Mock 数据
 * 业务说明：本项目复刻有道词典的核心查词流程，内置一份 CET4/CET6/考研 常用词库（32 个词条），
 * 作为「离线释义」的数据来源；同时为每日一句、热搜词、翻译示例提供 Mock 数据。
 */
import { DateUtil } from '../common/Theme';
import { DictionaryData, PhraseItem } from './DictionaryData';
import { HotWord, Sentence, Word, WordBookItem } from './Models';

export class MockData {
  private static wordCache: Word[] | null = null;
  private static baseWords: Word[] = MockData.createBaseWords();

  /** 内置词库：32 个核心词条 + 扩展的 120+ 常用词 */
  static words(): Word[] {
    if (MockData.wordCache === null) {
      const extra: Word[] = DictionaryData.parseWords(MockData.baseWords.length + 1);
      MockData.wordCache = MockData.baseWords.concat(extra);
    }
    return MockData.wordCache;
  }

  private static createBaseWords(): Word[] {
    return [
      {
        id: 1, word: 'abandon', phoneticUK: '/əˈbændən/', phoneticUS: '/əˈbændən/', pos: 'v.',
        trans: '放弃；抛弃；遗弃', enDef: 'to leave somebody or something and never return',
        example: 'They had to abandon the car in the snow.', exampleCn: '他们不得不把车丢弃在雪地里。',
        tags: ['CET4', '高频'], level: 2
      },
      {
        id: 2, word: 'ability', phoneticUK: '/əˈbɪləti/', phoneticUS: '/əˈbɪləti/', pos: 'n.',
        trans: '能力；才能', enDef: 'the fact of being able to do something',
        example: 'She has the ability to solve complex problems.', exampleCn: '她有解决复杂问题的能力。',
        tags: ['CET4'], level: 1
      },
      {
        id: 3, word: 'absorb', phoneticUK: '/əbˈzɔːb/', phoneticUS: '/əbˈzɔːrb/', pos: 'v.',
        trans: '吸收；使全神贯注', enDef: 'to take in a liquid, gas or other substance',
        example: 'Plants absorb water through their roots.', exampleCn: '植物通过根部吸收水分。',
        tags: ['CET4'], level: 2
      },
      {
        id: 4, word: 'abstract', phoneticUK: '/ˈæbstrækt/', phoneticUS: '/ˈæbstrækt/', pos: 'adj. / n.',
        trans: '抽象的；摘要', enDef: 'based on general ideas rather than physical reality',
        example: 'Beauty is an abstract concept.', exampleCn: '美是一个抽象的概念。',
        tags: ['CET4', '考研'], level: 3
      },
      {
        id: 5, word: 'academic', phoneticUK: '/ˌækəˈdemɪk/', phoneticUS: '/ˌækəˈdemɪk/', pos: 'adj.',
        trans: '学术的；学业的', enDef: 'connected with education, schools and studying',
        example: 'Her academic performance improved a lot.', exampleCn: '她的学业成绩提高了很多。',
        tags: ['CET4', '高频'], level: 2
      },
      {
        id: 6, word: 'accumulate', phoneticUK: '/əˈkjuːmjəleɪt/', phoneticUS: '/əˈkjuːmjəleɪt/', pos: 'v.',
        trans: '积累；积聚', enDef: 'to gradually get more and more of something',
        example: 'Dust had accumulated on the shelves.', exampleCn: '架子上积满了灰尘。',
        tags: ['CET6', '考研'], level: 3
      },
      {
        id: 7, word: 'achieve', phoneticUK: '/əˈtʃiːv/', phoneticUS: '/əˈtʃiːv/', pos: 'v.',
        trans: '实现；达到；完成', enDef: 'to succeed in reaching a goal',
        example: 'He achieved his goal of passing CET-6.', exampleCn: '他实现了通过六级的目标。',
        tags: ['CET4', '高频'], level: 1
      },
      {
        id: 8, word: 'adapt', phoneticUK: '/əˈdæpt/', phoneticUS: '/əˈdæpt/', pos: 'v.',
        trans: '适应；改编', enDef: 'to change your behaviour to suit new conditions',
        example: 'Freshmen need time to adapt to campus life.', exampleCn: '新生需要时间适应校园生活。',
        tags: ['CET4'], level: 2
      },
      {
        id: 9, word: 'adequate', phoneticUK: '/ˈædɪkwət/', phoneticUS: '/ˈædɪkwət/', pos: 'adj.',
        trans: '足够的；适当的', enDef: 'enough in quantity or good enough in quality',
        example: 'The room has adequate lighting for reading.', exampleCn: '这个房间的采光足够阅读。',
        tags: ['CET6'], level: 3
      },
      {
        id: 10, word: 'advocate', phoneticUK: '/ˈædvəkeɪt/', phoneticUS: '/ˈædvəkeɪt/', pos: 'v. / n.',
        trans: '提倡；拥护者', enDef: 'to support something publicly',
        example: 'Many teachers advocate learning by doing.', exampleCn: '许多老师提倡在做中学。',
        tags: ['CET6', '考研'], level: 3
      },
      {
        id: 11, word: 'alternative', phoneticUK: '/ɔːlˈtɜːnətɪv/', phoneticUS: '/ɔːlˈtɜːrnətɪv/', pos: 'n. / adj.',
        trans: '替代方案；可供替代的', enDef: 'a thing that can be chosen instead of another',
        example: 'We need an alternative plan.', exampleCn: '我们需要一个替代方案。',
        tags: ['CET4'], level: 2
      },
      {
        id: 12, word: 'ambiguous', phoneticUK: '/æmˈbɪɡjuəs/', phoneticUS: '/æmˈbɪɡjuəs/', pos: 'adj.',
        trans: '模棱两可的；含糊的', enDef: 'having more than one possible meaning',
        example: 'His answer was deliberately ambiguous.', exampleCn: '他的回答故意含糊其辞。',
        tags: ['CET6', '考研'], level: 3
      },
      {
        id: 13, word: 'analyze', phoneticUK: '/ˈænəlaɪz/', phoneticUS: '/ˈænəlaɪz/', pos: 'v.',
        trans: '分析；解析', enDef: 'to examine something in detail',
        example: 'We should analyze the data before drawing conclusions.', exampleCn: '我们应该先分析数据再下结论。',
        tags: ['CET4', '高频'], level: 2
      },
      {
        id: 14, word: 'anticipate', phoneticUK: '/ænˈtɪsɪpeɪt/', phoneticUS: '/ænˈtɪsɪpeɪt/', pos: 'v.',
        trans: '预料；期望', enDef: 'to expect something to happen',
        example: 'We anticipate a rise in demand.', exampleCn: '我们预计需求会上升。',
        tags: ['CET6', '考研'], level: 3
      },
      {
        id: 15, word: 'apparent', phoneticUK: '/əˈpærənt/', phoneticUS: '/əˈpærənt/', pos: 'adj.',
        trans: '明显的；表面上的', enDef: 'easy to see or understand',
        example: 'It was apparent that she was tired.', exampleCn: '很明显她累了。',
        tags: ['CET4'], level: 2
      },
      {
        id: 16, word: 'appreciate', phoneticUK: '/əˈpriːʃieɪt/', phoneticUS: '/əˈpriːʃieɪt/', pos: 'v.',
        trans: '欣赏；感激；理解', enDef: 'to recognize the good qualities of something',
        example: 'I really appreciate your help.', exampleCn: '我非常感谢你的帮助。',
        tags: ['CET4', '高频'], level: 2
      },
      {
        id: 17, word: 'approach', phoneticUK: '/əˈprəʊtʃ/', phoneticUS: '/əˈproʊtʃ/', pos: 'n. / v.',
        trans: '方法；途径；接近', enDef: 'a way of dealing with something',
        example: 'This approach works well in practice.', exampleCn: '这种方法在实践中效果很好。',
        tags: ['CET4', '高频'], level: 2
      },
      {
        id: 18, word: 'appropriate', phoneticUK: '/əˈprəʊpriət/', phoneticUS: '/əˈproʊpriət/', pos: 'adj.',
        trans: '恰当的；合适的', enDef: 'suitable or right for a particular situation',
        example: 'Wear appropriate clothes for the interview.', exampleCn: '面试要穿合适的衣服。',
        tags: ['CET4'], level: 2
      },
      {
        id: 19, word: 'assume', phoneticUK: '/əˈsjuːm/', phoneticUS: '/əˈsuːm/', pos: 'v.',
        trans: '假定；承担；呈现', enDef: 'to think that something is true without proof',
        example: 'I assume you have read the notice.', exampleCn: '我假设你已经读过通知了。',
        tags: ['CET4'], level: 2
      },
      {
        id: 20, word: 'attitude', phoneticUK: '/ˈætɪtjuːd/', phoneticUS: '/ˈætɪtuːd/', pos: 'n.',
        trans: '态度；看法', enDef: 'the way you think and feel about something',
        example: 'A positive attitude helps you learn faster.', exampleCn: '积极的态度能让你学得更快。',
        tags: ['CET4'], level: 1
      },
      {
        id: 21, word: 'benefit', phoneticUK: '/ˈbenɪfɪt/', phoneticUS: '/ˈbenɪfɪt/', pos: 'n. / v.',
        trans: '益处；使受益', enDef: 'an advantage that something gives you',
        example: 'Reading brings long-term benefits.', exampleCn: '阅读带来长期的好处。',
        tags: ['CET4', '高频'], level: 1
      },
      {
        id: 22, word: 'challenge', phoneticUK: '/ˈtʃælɪndʒ/', phoneticUS: '/ˈtʃælɪndʒ/', pos: 'n. / v.',
        trans: '挑战；质疑', enDef: 'a new or difficult task that tests ability',
        example: 'Learning a language is a challenge worth taking.',
        exampleCn: '学一门语言是值得接受的挑战。', tags: ['CET4', '高频'], level: 1
      },
      {
        id: 23, word: 'concentrate', phoneticUK: '/ˈkɒnsntreɪt/', phoneticUS: '/ˈkɑːnsntreɪt/', pos: 'v.',
        trans: '集中（注意力）；浓缩', enDef: 'to give all your attention to something',
        example: 'It is hard to concentrate in a noisy room.',
        exampleCn: '在嘈杂的房间里很难集中注意力。', tags: ['CET4'], level: 2
      },
      {
        id: 24, word: 'confidence', phoneticUK: '/ˈkɒnfɪdəns/', phoneticUS: '/ˈkɑːnfɪdəns/', pos: 'n.',
        trans: '信心；信任', enDef: 'the feeling that you can rely on yourself',
        example: 'Practice builds confidence in speaking.', exampleCn: '练习能建立开口说的信心。',
        tags: ['CET4'], level: 1
      },
      {
        id: 25, word: 'contribute', phoneticUK: '/kənˈtrɪbjuːt/', phoneticUS: '/kənˈtrɪbjuːt/', pos: 'v.',
        trans: '贡献；促成；投稿', enDef: 'to give something to help achieve something',
        example: 'Everyone contributed ideas to the project.', exampleCn: '每个人都为这个项目贡献了想法。',
        tags: ['CET4', '高频'], level: 2
      },
      {
        id: 26, word: 'demonstrate', phoneticUK: '/ˈdemənstreɪt/', phoneticUS: '/ˈdemənstreɪt/', pos: 'v.',
        trans: '证明；演示；示范', enDef: 'to show something clearly by giving evidence',
        example: 'The experiment demonstrates the theory.', exampleCn: '这个实验证明了该理论。',
        tags: ['CET4'], level: 2
      },
      {
        id: 27, word: 'dictionary', phoneticUK: '/ˈdɪkʃənri/', phoneticUS: '/ˈdɪkʃəneri/', pos: 'n.',
        trans: '词典；字典', enDef: 'a book or app that lists words and their meanings',
        example: 'I look up new words in the dictionary.', exampleCn: '我用词典查生词。',
        tags: ['CET4', '基础'], level: 1
      },
      {
        id: 28, word: 'efficient', phoneticUK: '/ɪˈfɪʃnt/', phoneticUS: '/ɪˈfɪʃnt/', pos: 'adj.',
        trans: '高效的；有效率的', enDef: 'doing something well without wasting time',
        example: 'Spaced repetition is an efficient way to memorize words.',
        exampleCn: '间隔重复是记单词的高效方法。', tags: ['CET4', '高频'], level: 2
      },
      {
        id: 29, word: 'emphasize', phoneticUK: '/ˈemfəsaɪz/', phoneticUS: '/ˈemfəsaɪz/', pos: 'v.',
        trans: '强调；着重', enDef: 'to give special importance to something',
        example: 'The teacher emphasized the key points.', exampleCn: '老师强调了重点。',
        tags: ['CET4'], level: 2
      },
      {
        id: 30, word: 'generate', phoneticUK: '/ˈdʒenəreɪt/', phoneticUS: '/ˈdʒenəreɪt/', pos: 'v.',
        trans: '产生；生成；引起', enDef: 'to produce or create something',
        example: 'The new policy generated much discussion.', exampleCn: '新政策引起了大量讨论。',
        tags: ['CET4'], level: 2
      },
      {
        id: 31, word: 'harmony', phoneticUK: '/ˈhɑːməni/', phoneticUS: '/ˈhɑːrməni/', pos: 'n.',
        trans: '和谐；融洽；和声', enDef: 'a state of peaceful existence together',
        example: 'Students live in harmony with each other.', exampleCn: '同学们相处融洽。',
        tags: ['CET4'], level: 1
      },
      {
        id: 32, word: 'memorize', phoneticUK: '/ˈmeməraɪz/', phoneticUS: '/ˈmeməraɪz/', pos: 'v.',
        trans: '记住；背诵', enDef: 'to learn something by heart',
        example: 'Memorize ten words a day and review them weekly.',
        exampleCn: '每天记十个单词，每周复习一次。', tags: ['CET4', '高频'], level: 1
      }
    ];
  }

  static wordOf(keyword: string): Word | undefined {
    const key: string = keyword.trim().toLowerCase();
    return MockData.words().find((w: Word) => w.word === key);
  }

  static hotWords(): HotWord[] {
    return [
      { word: 'strong', trans: '强壮的；坚强的', trend: 98 },
      { word: 'abandon', trans: '放弃；抛弃', trend: 95 },
      { word: 'beautiful', trans: '美丽的；美好的', trend: 92 },
      { word: 'challenge', trans: '挑战；质疑', trend: 88 },
      { word: 'improve', trans: '改善；提高', trend: 85 },
      { word: 'appreciate', trans: '欣赏；感激', trend: 82 },
      { word: 'efficient', trans: '高效的', trend: 79 },
      { word: 'confidence', trans: '信心；信任', trend: 76 },
      { word: 'knowledge', trans: '知识；学问', trend: 72 },
      { word: 'dream', trans: '梦想；梦', trend: 70 }
    ];
  }

  /** 常用短语（翻译页、短语直译） */
  static phrases(): PhraseItem[] {
    return DictionaryData.phrases();
  }

  /** 每日一句（首页 Swiper 轮播） */
  static sentences(): Sentence[] {
    return [
      {
        id: 1,
        en: 'The limits of my language mean the limits of my world.',
        cn: '我语言的界限，就是我世界的界限。',
        author: 'Ludwig Wittgenstein',
        tag: '语言与思维'
      },
      {
        id: 2,
        en: 'Learning is a treasure that will follow its owner everywhere.',
        cn: '学问是一笔财富，走到哪里都跟随其主人。',
        author: 'Chinese Proverb',
        tag: '学习'
      },
      {
        id: 3,
        en: 'Success is the sum of small efforts repeated day in and day out.',
        cn: '成功是日复一日小小努力的总和。',
        author: 'Robert Collier',
        tag: '坚持'
      },
      {
        id: 4,
        en: 'A different language is a different vision of life.',
        cn: '不同的语言，就是看待生活的不同视角。',
        author: 'Federico Fellini',
        tag: '视野'
      }
    ];
  }

  /** 首次启动写入生词本的示例数据，保证生词本页有内容可演示 */
  static demoWordBook(): WordBookItem[] {
    const time: string = DateUtil.nowDateTime();
    return [
      {
        id: 0, wordId: 4, word: 'abstract', trans: '抽象的；摘要', phonetic: '/ˈæbstrækt/',
        addedAt: time, mastered: 0, reviewCount: 1
      },
      {
        id: 0, wordId: 12, word: 'ambiguous', trans: '模棱两可的；含糊的', phonetic: '/æmˈbɪɡjuəs/',
        addedAt: time, mastered: 0, reviewCount: 0
      },
      {
        id: 0, wordId: 28, word: 'efficient', trans: '高效的；有效率的', phonetic: '/ɪˈfɪʃnt/',
        addedAt: time, mastered: 1, reviewCount: 3
      }
    ];
  }

  /** 翻译页使用的双向术语表（词库 + 短语自动生成） */
  static glossary(): Map<string, string> {
    const map: Map<string, string> = new Map<string, string>();
    MockData.words().forEach((item: Word) => {
      map.set(item.word.toLowerCase(), item.trans);
    });
    MockData.phrases().forEach((item: PhraseItem) => {
      map.set(item.en.toLowerCase(), item.zh);
    });
    return map;
  }
}
