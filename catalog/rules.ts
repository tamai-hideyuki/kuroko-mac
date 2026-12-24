// 安全ルール1〜9。違反を文章の配列で返すだけで、ファイルもOSも触らない。

export const ALLOWED = {
  kind: ["tool", "internal", "user_only", "procedure", "connector"],
  risk: ["low", "medium", "high"],
  confirm: ["none", "conditional", "before_run", "every_time", "approved_by_user", "run_by_user"],
  returns: ["result", "names", "content", "image"],
  feasibility: ["A", "B", "C"],
  priority: ["S", "A", "B", "Z"],
} as const;

type Field = keyof typeof ALLOWED;
const FIELDS = Object.keys(ALLOWED) as Field[];

export type Tool = { [F in Field]: (typeof ALLOWED)[F][number] } & {
  id: string;
  name: string;
  category: string;
  summary: string;
  example: string;
  approach: string;
  destination: string;
  /** 引数の名前と説明。値はすべて文字列 */
  args?: Record<string, string>;
  /** 読むだけの道具か。省くと、返す情報から決める */
  readOnly?: boolean;
  /** 省いてよい引数 */
  optionalArgs?: Record<string, string>;
};

export function findViolations(tools: Tool[]): string[] {
  const found: string[] = [];
  const ids = new Set<string>();
  const names = new Set<string>();

  for (const t of tools) {
    const ng = (rule: string) => found.push(`${t.id} ${t.name}: ${rule}`);

    for (const f of FIELDS) {
      if (!(ALLOWED[f] as readonly string[]).includes(t[f])) ng(`形式: ${f} の値が不正 (${t[f]})`);
    }
    if (ids.has(t.id)) ng("形式: IDが重複");
    if (names.has(t.name)) ng("形式: 名前が重複");
    ids.add(t.id);
    names.add(t.name);

    const everyTime = t.confirm === "every_time";
    const byUser = t.confirm === "run_by_user";
    const notCallable = t.kind === "internal" || t.kind === "user_only";

    if (t.risk === "high" && !everyTime && !byUser) ng("ルール1: 危険度が高なら、毎回OKか本人が実行");
    // シート側の例外6件（V02 V08 V10 K05 P02 P05）は、カタログに入れる時に足す
    if (t.returns === "content" && (t.confirm === "none" || t.risk === "low")) ng("ルール2: 本文を返すなら、確認つきで危険度は中以上");
    if (t.returns === "image" && !everyTime) ng("ルール3: 画像を返すなら、毎回OK");
    if (t.priority === "S" && (t.risk === "high" || t.feasibility === "C")) ng("ルール4: 優先度Sは、危険度が高でなく見込みがCでない");
    if (t.feasibility === "C" && t.priority !== "Z") ng("ルール5: 見込みCは優先度Z");
    if (byUser && t.risk !== "high") ng("ルール6: 本人が実行は、危険度が高だけ");
    if (byUser !== t.name.endsWith("_prepare")) ng("ルール6: 本人が実行の名前は _prepare で終わる（他は使わない）");
    if (t.priority === "S" && t.category === "入力") ng("ルール7: 優先度Sに入力カテゴリを入れない");
    if (t.priority === "S" && t.kind === "tool" && t.returns === "content") ng("ルール8: 優先度Sのツールは本文を返さない");
    if (notCallable && t.confirm !== "none" && t.confirm !== "before_run") ng("ルール9: AIが呼べないものの確認は、なしか実行前OK");
    if (t.priority === "Z") ng("ルール9: 優先度Zはカタログに登録しない");
    if (t.approach.includes("常駐") && t.feasibility === "A") ng("ルール9: 常駐が要るものは見込みB以下");
  }
  return found;
}
