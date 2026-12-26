/**
 * 备考目标（词书）配置
 * 业务说明：模仿有道词典「词书 / 备考目标」能力，用户可在四级、六级、考研、雅思、托福、
 *          通用英语之间切换目标；目标决定首页「每日一词」的取词范围、建议每日学习量，
 *          以及「我的」页备考身份标识，并通过首选项持久化，重启后仍保持。
 */
import { MockData } from './MockData';
import { Word } from './Models';

export interface ExamGoal {
  key: string;        // 存储用主键
  name: string;       // 简称：四级 / 六级 / 考研 ...
  fullName: string;   // 全称
  badge: string;      // 「我的」页身份标签
  tag: string;        // 对应词库标签
  dailyGoal: number;  // 建议每日学习词数
  icon: string;       // 圆形图标内文字
  color: string;      // 主色
  bg: string;         // 浅底色
  desc: string;       // 一句话说明
}

export class ExamGoals {
  static readonly DEFAULT_KEY: string = 'cet4';

  static readonly LIST: ExamGoal[] = [
    {
      key: 'cet4', name: '四级', fullName: '大学英语四级 CET-4', badge: 'CET-4 备考中',
      tag: 'CET4', dailyGoal: 15, icon: '4', color: '#3366FF', bg: '#EEF4FF',
      desc: '四级核心词 · 听力阅读写作高频'
    },
    {
      key: 'cet6', name: '六级', fullName: '大学英语六级 CET-6', badge: 'CET-6 备考中',
      tag: 'CET6', dailyGoal: 20, icon: '6', color: '#7A5AF8', bg: '#F4F0FF',
      desc: '六级核心词 · 学术与长难句高频'
    },
    {
      key: 'kaoyan', name: '考研', fullName: '考研英语（一 / 二）', badge: '考研备考中',
      tag: '考研', dailyGoal: 25, icon: '研', color: '#0BA5EC', bg: '#E8F6FD',
      desc: '考研高频词 · 阅读真题核心词'
    },
    {
      key: 'ielts', name: '雅思', fullName: '雅思 IELTS', badge: '雅思备考中',
      tag: '雅思', dailyGoal: 20, icon: '雅', color: '#F79009', bg: '#FFF5E8',
      desc: '雅思场景词 · 听力阅读学术词'
    },
    {
      key: 'toefl', name: '托福', fullName: '托福 TOEFL', badge: '托福备考中',
      tag: '托福', dailyGoal: 20, icon: '托', color: '#F04438', bg: '#FEECEC',
      desc: '托福学术词 · 校园讲座高频词'
    },
    {
      key: 'general', name: '通用', fullName: '通用英语 · 日常交流', badge: '通用英语学习',
      tag: '基础', dailyGoal: 10, icon: '通', color: '#12B76A', bg: '#E8F8F1',
      desc: '基础常用词 · 日常生活高频'
    }
  ];

  static find(key: string): ExamGoal {
    for (let i = 0; i < ExamGoals.LIST.length; i++) {
      if (ExamGoals.LIST[i].key === key) {
        return ExamGoals.LIST[i];
      }
    }
    return ExamGoals.LIST[0];
  }

  /** 目标词库内的词条（用于每日一词、词量展示） */
  static pool(goal: ExamGoal): Word[] {
    return MockData.words().filter((item: Word) => item.tags.indexOf(goal.tag) >= 0);
  }

  static wordCount(goal: ExamGoal): number {
    return ExamGoals.pool(goal).length;
  }
}
