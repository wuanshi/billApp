import { BillKind } from '../model/BillModels';

export class CategoryItem {
  name: string = '';
  kind: string = '';
  color: string = '#8A8178';
}

class CategoryRule {
  word: string = '';
  category: string = '';
  billType: string = '';
}

let expenseCache: CategoryItem[] | undefined = undefined;
let incomeCache: CategoryItem[] | undefined = undefined;
let ruleCache: CategoryRule[] | undefined = undefined;

function item(name: string, kind: string, color: string): CategoryItem {
  let value = new CategoryItem();
  value.name = name;
  value.kind = kind;
  value.color = color;
  return value;
}

function expenseList(): CategoryItem[] {
  if (expenseCache !== undefined) {
    return expenseCache;
  }
  let list: CategoryItem[] = [];
  list.push(item('餐饮', BillKind.EXPENSE, '#D4533A'));
  list.push(item('交通', BillKind.EXPENSE, '#2F6F62'));
  list.push(item('购物', BillKind.EXPENSE, '#C47A2C'));
  list.push(item('居住', BillKind.EXPENSE, '#5E6E82'));
  list.push(item('娱乐', BillKind.EXPENSE, '#7B5B8C'));
  list.push(item('医疗', BillKind.EXPENSE, '#C45C70'));
  list.push(item('教育', BillKind.EXPENSE, '#3B6D90'));
  list.push(item('通讯', BillKind.EXPENSE, '#3E7C6A'));
  list.push(item('人情', BillKind.EXPENSE, '#A56B45'));
  list.push(item('其他', BillKind.EXPENSE, '#8A8178'));
  expenseCache = list;
  return list;
}

function incomeList(): CategoryItem[] {
  if (incomeCache !== undefined) {
    return incomeCache;
  }
  let list: CategoryItem[] = [];
  list.push(item('工资', BillKind.INCOME, '#1E7A4D'));
  list.push(item('奖金', BillKind.INCOME, '#2C8F62'));
  list.push(item('理财', BillKind.INCOME, '#1D6A5C'));
  list.push(item('红包', BillKind.INCOME, '#D4533A'));
  list.push(item('报销', BillKind.INCOME, '#3B6D90'));
  list.push(item('其他', BillKind.INCOME, '#8A8178'));
  incomeCache = list;
  return list;
}

export function categoriesOf(kind: string): CategoryItem[] {
  if (kind === BillKind.INCOME) {
    return incomeList();
  }
  return expenseList();
}

export function filterCategories(billType: string): CategoryItem[] {
  if (billType === BillKind.INCOME) {
    return incomeList();
  }
  if (billType === BillKind.EXPENSE) {
    return expenseList();
  }
  let list: CategoryItem[] = [];
  let expense = expenseList();
  for (let i = 0; i < expense.length; i++) {
    list.push(expense[i]);
  }
  let income = incomeList();
  for (let i = 0; i < income.length; i++) {
    let exists = false;
    for (let j = 0; j < list.length; j++) {
      if (list[j].name === income[i].name) {
        exists = true;
        break;
      }
    }
    if (!exists) {
      list.push(income[i]);
    }
  }
  return list;
}

export function categoryVisible(name: string, billType: string): boolean {
  if (name.length === 0) {
    return true;
  }
  let list = filterCategories(billType);
  for (let i = 0; i < list.length; i++) {
    if (list[i].name === name) {
      return true;
    }
  }
  return false;
}

export function colorOf(name: string): string {
  let expense = expenseList();
  for (let i = 0; i < expense.length; i++) {
    if (expense[i].name === name) {
      return expense[i].color;
    }
  }
  let income = incomeList();
  for (let i = 0; i < income.length; i++) {
    if (income[i].name === name) {
      return income[i].color;
    }
  }
  return '#8A8178';
}

export function expenseColor(): string {
  return '#D4533A';
}

export function incomeColor(): string {
  return '#1E7A4D';
}

function addRule(list: CategoryRule[], word: string, category: string, billType: string): void {
  let rule = new CategoryRule();
  rule.word = word;
  rule.category = category;
  rule.billType = billType;
  list.push(rule);
}

function rules(): CategoryRule[] {
  if (ruleCache !== undefined) {
    return ruleCache;
  }
  let list: CategoryRule[] = [];
  addRule(list, '工资', '工资', BillKind.INCOME);
  addRule(list, '薪资', '工资', BillKind.INCOME);
  addRule(list, '薪水', '工资', BillKind.INCOME);
  addRule(list, '奖金', '奖金', BillKind.INCOME);
  addRule(list, '年终奖', '奖金', BillKind.INCOME);
  addRule(list, '理财', '理财', BillKind.INCOME);
  addRule(list, '利息', '理财', BillKind.INCOME);
  addRule(list, '基金', '理财', BillKind.INCOME);
  addRule(list, '报销', '报销', BillKind.INCOME);
  addRule(list, '红包', '红包', BillKind.INCOME);
  addRule(list, '奶茶', '餐饮', BillKind.EXPENSE);
  addRule(list, '咖啡', '餐饮', BillKind.EXPENSE);
  addRule(list, '星巴克', '餐饮', BillKind.EXPENSE);
  addRule(list, '外卖', '餐饮', BillKind.EXPENSE);
  addRule(list, '美团', '餐饮', BillKind.EXPENSE);
  addRule(list, '饿了么', '餐饮', BillKind.EXPENSE);
  addRule(list, '食堂', '餐饮', BillKind.EXPENSE);
  addRule(list, '餐厅', '餐饮', BillKind.EXPENSE);
  addRule(list, '火锅', '餐饮', BillKind.EXPENSE);
  addRule(list, '早餐', '餐饮', BillKind.EXPENSE);
  addRule(list, '午餐', '餐饮', BillKind.EXPENSE);
  addRule(list, '晚餐', '餐饮', BillKind.EXPENSE);
  addRule(list, '肯德基', '餐饮', BillKind.EXPENSE);
  addRule(list, '麦当劳', '餐饮', BillKind.EXPENSE);
  addRule(list, '地铁', '交通', BillKind.EXPENSE);
  addRule(list, '公交', '交通', BillKind.EXPENSE);
  addRule(list, '滴滴', '交通', BillKind.EXPENSE);
  addRule(list, '打车', '交通', BillKind.EXPENSE);
  addRule(list, '出租', '交通', BillKind.EXPENSE);
  addRule(list, '高铁', '交通', BillKind.EXPENSE);
  addRule(list, '火车', '交通', BillKind.EXPENSE);
  addRule(list, '机票', '交通', BillKind.EXPENSE);
  addRule(list, '航空', '交通', BillKind.EXPENSE);
  addRule(list, '加油', '交通', BillKind.EXPENSE);
  addRule(list, '停车', '交通', BillKind.EXPENSE);
  addRule(list, '过路费', '交通', BillKind.EXPENSE);
  addRule(list, '单车', '交通', BillKind.EXPENSE);
  addRule(list, '哈啰', '交通', BillKind.EXPENSE);
  addRule(list, '超市', '购物', BillKind.EXPENSE);
  addRule(list, '淘宝', '购物', BillKind.EXPENSE);
  addRule(list, '天猫', '购物', BillKind.EXPENSE);
  addRule(list, '京东', '购物', BillKind.EXPENSE);
  addRule(list, '拼多多', '购物', BillKind.EXPENSE);
  addRule(list, '便利店', '购物', BillKind.EXPENSE);
  addRule(list, '百货', '购物', BillKind.EXPENSE);
  addRule(list, '盒马', '购物', BillKind.EXPENSE);
  addRule(list, '房租', '居住', BillKind.EXPENSE);
  addRule(list, '租金', '居住', BillKind.EXPENSE);
  addRule(list, '水费', '居住', BillKind.EXPENSE);
  addRule(list, '电费', '居住', BillKind.EXPENSE);
  addRule(list, '燃气', '居住', BillKind.EXPENSE);
  addRule(list, '物业', '居住', BillKind.EXPENSE);
  addRule(list, '宽带', '居住', BillKind.EXPENSE);
  addRule(list, '电影', '娱乐', BillKind.EXPENSE);
  addRule(list, '游戏', '娱乐', BillKind.EXPENSE);
  addRule(list, '门票', '娱乐', BillKind.EXPENSE);
  addRule(list, '景区', '娱乐', BillKind.EXPENSE);
  addRule(list, '医院', '医疗', BillKind.EXPENSE);
  addRule(list, '药店', '医疗', BillKind.EXPENSE);
  addRule(list, '药房', '医疗', BillKind.EXPENSE);
  addRule(list, '诊所', '医疗', BillKind.EXPENSE);
  addRule(list, '体检', '医疗', BillKind.EXPENSE);
  addRule(list, '挂号', '医疗', BillKind.EXPENSE);
  addRule(list, '学费', '教育', BillKind.EXPENSE);
  addRule(list, '培训', '教育', BillKind.EXPENSE);
  addRule(list, '课程', '教育', BillKind.EXPENSE);
  addRule(list, '教材', '教育', BillKind.EXPENSE);
  addRule(list, '书店', '教育', BillKind.EXPENSE);
  addRule(list, '话费', '通讯', BillKind.EXPENSE);
  addRule(list, '流量', '通讯', BillKind.EXPENSE);
  addRule(list, '手机充值', '通讯', BillKind.EXPENSE);
  addRule(list, '礼金', '人情', BillKind.EXPENSE);
  addRule(list, '随礼', '人情', BillKind.EXPENSE);
  addRule(list, '份子', '人情', BillKind.EXPENSE);
  addRule(list, '红包', '人情', BillKind.EXPENSE);
  addRule(list, '转账', '人情', BillKind.EXPENSE);
  ruleCache = list;
  return list;
}

export function guessCategory(text: string, billType: string): string {
  let list = rules();
  for (let i = 0; i < list.length; i++) {
    let rule = list[i];
    if (rule.billType !== billType) {
      continue;
    }
    if (text.indexOf(rule.word) >= 0) {
      return rule.category;
    }
  }
  return '其他';
}

export function normalizeCategory(raw: string, billType: string, hint: string): string {
  let name = raw.trim();
  if (name === '餐饮美食' || name === '美食') {
    return '餐饮';
  }
  if (name === '日用百货' || name === '服饰装扮' || name === '家居家装' || name === '数码电器') {
    return '购物';
  }
  if (name === '交通出行' || name === '爱车养车') {
    return '交通';
  }
  if (name === '文化休闲' || name === '运动户外' || name === '休闲娱乐') {
    return '娱乐';
  }
  if (name === '医疗健康' || name === '健康保健') {
    return '医疗';
  }
  if (name === '住房物业' || name === '生活缴费') {
    return '居住';
  }
  if (name === '教育培训') {
    return '教育';
  }
  if (name === '充值缴费' || name === '通讯物流') {
    return '通讯';
  }
  if (name === '人情往来' || name === '转账红包' || name === '微信红包') {
    return billType === BillKind.INCOME ? '红包' : '人情';
  }
  if (name.length === 0 || name === '收入' || name === '退款' || name === '账户存取' || name === '商户消费' ||
    name === '扫二维码付款' || name === '二维码收款' || name === '转账' || name === '群收款' ||
    name === '未分类' || name === '/') {
    return guessCategory(hint + name, billType);
  }
  if (name.length > 12) {
    return guessCategory(name + hint, billType);
  }
  return name;
}
