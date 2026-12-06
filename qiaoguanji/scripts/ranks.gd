extends RefCounted

# Shared by the original game and the first-person shop.
static func ladder(opened:int,total:int,kinds:int,rare:int,epic:int,legendary:int,myth:int,currency:String="")->Array:
	return [
		["寻宝学徒","万事开头难，再来一局吧。",[]],
		["罐子克星","小有收获，江湖路还长。",[["敲破罐子",opened,10,""]]],
		["鉴宝行家","眼光和手气都不赖。",[["累计挖出价值",total,1500,currency],["稀有及以上物品",rare,2,""]]],
		["古董猎人","一把古剑，足以载入铺子的账本。",[["史诗及以上物品",epic,1,""],["累计挖出价值",total,5000,currency]]],
		["收藏大家","满屋珍品，件件有来历。",[["图鉴收集（种）",kinds,9,""],["累计挖出价值",total,15000,currency]]],
		["龙玺持有者","你亲手敲出了传说中的至宝，这一局值了！",[["传说及以上物品",legendary,1,""],["累计挖出价值",total,30000,currency]]],
		["敲罐宗师","天下罐子，皆在你锤下。",[["传说及以上物品",legendary,2,""],["图鉴收集（种）",kinds,16,""],["累计挖出价值",total,100000,currency]]],
		["神话缔造者","传说之上还有神话，而你亲手敲了出来。",[["神话及以上物品",myth,1,""]]]
	]

static func shop_ladder(opened: int, kinds: int, rare: int, epic: int, legendary: int, myth: int, peak_synergies: int = 0) -> Array:
	return [
		["寻宝学徒", "旧物铺刚刚开张，切忌盲目挥锤。", []],
		["罐子克星", "案上铜银，你已能稳手开罐。", [["敲破罐子", opened, 4]]],
		["鉴宝行家", "你已经摸清了几分器物门道。", [["图鉴收录", kinds, 8], ["稀有及以上藏品", rare, 2]]],
		["古董猎人", "几件史诗重器，已足以撑起小铺门面。", [["图鉴收录", kinds, 18], ["史诗及以上藏品", epic, 3]]],
		["收藏大家", "货架日丰，懂得量锤选罐方能久存。", [["图鉴收录", kinds, 26], ["史诗及以上藏品", epic, 6], ["敲破罐子", opened, 28]]],
		["传世掌柜", "传说重器入账，已成一方名铺。", [["图鉴收录", kinds, 36], ["传说及以上藏品", legendary, 2], ["敲破罐子", opened, 42]]],
		["敲罐宗师", "懂配锤、善搭柜，一套雅集便能化腐朽为神奇。", [["图鉴收录", kinds, 34], ["传说及以上藏品", legendary, 1], ["激活套装特效", peak_synergies, 1], ["敲破罐子", opened, 42]]],
		["神话缔造者", "天时、地利、人和尽聚一炉，传世神话由你亲手缔造！", [["神话及以上藏品", myth, 2], ["图鉴收录", kinds, 54], ["传说及以上藏品", legendary, 8], ["同时激活套装", peak_synergies, 2]]],
	]

static func current(ladder_rows:Array)->int:
	var best=0
	for index in ladder_rows.size():
		if ladder_rows[index][2].all(func(requirement):return requirement[1]>=requirement[2]):best=index
	return best
