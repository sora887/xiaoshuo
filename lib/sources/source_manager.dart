import '../models/source.dart';
import 'aixdzs_source.dart';
import 'wenku8_source.dart';

/// 管理所有可用书源：内置 + 自定义规则源。
class SourceManager {
  /// 内置源（不可删除）。
  List<BookSource> builtin() => [Wenku8Source(), AixdzsSource()];

  /// 默认规则源模板（可编辑、可删除）。
  List<SourceRule> defaultRules() => List.of(defaultRuleTemplates);

  /// 根据规则构造源实例。
  BookSource ofRule(SourceRule r) => ruleSourceOf(r);
}

/// 与 source.dart 中的 defaultRules 保持同步（此处仅做别名引用，避免重复定义）。
const defaultRuleTemplates = defaultRules;
