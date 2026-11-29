extends RefCounted
class_name StoryData
## Complete 24-Chapter Pure Story Mode (4 Protagonists × 6 Chapters) adapted from
## the 《FX战士久留美》 manga & 2026 TV anime, plus local progression persistence
## (first run plays sequentially Ch.1->Ch.6; clearing Ch.6 unlocks free Chapter Select!).

const SAVE_PATH := "user://fx_story_progress_v1.json"

const CAMPAIGNS := {
	"kurumi": {
		"arc_title": "2,000万复仇物语 · FX战士诞生",
		"chapters": [
			{
				"num": 1, "stage_idx": 0, "title": "第1话 · 午夜第一张多单",
				"boss_id": "mebuki", "boss_title": "乐天派满仓赌徒 · 投资同好", "boss_name": "山师 芽吹",
				"hp_mult": 0.78, "ai_diff": 0, "aura": Color(1.0, 0.80, 0.25),
				"pre": [
					{"side": "p1", "name": "福贺 久留美", "text": "妈妈留下的 2,000 万日元缺口……只要在外汇市场把钱赢回来，就一定能弥补一切！"},
					{"side": "boss", "name": "山师 芽吹", "text": "久留美前辈！听说你也在做 FX 呀？美盘非农马上公布了，直接 25 倍杠杆干进去才带感嘛！"},
					{"side": "p1", "name": "福贺 久留美", "text": "等、等等！芽吹，一上来就满仓 25 倍杠杆也太乱来了吧——"},
					{"side": "boss", "name": "山师 芽吹", "text": "嘿嘿，不想上班就得敢赌一把！先接下我这招「满仓追多拳」再说！"},
				],
				"post": [
					{"side": "boss", "name": "山师 芽吹", "text": "呜哇——不愧是久留美前辈，出拳好重反应好快！"},
					{"side": "p1", "name": "福贺 久留美", "text": "呼……心跳好快……但这种赢下第一单的感觉，我好像懂了！"},
				],
			},
			{
				"num": 2, "stage_idx": 1, "title": "第2话 · 布林带下的冷水",
				"boss_id": "mochiko", "boss_title": "绝对理性之壁 · 千万资产好友", "boss_name": "小金 萌智子",
				"hp_mult": 0.90, "ai_diff": 0, "aura": Color(0.68, 0.45, 1.0),
				"pre": [
					{"side": "boss", "name": "小金 萌智子", "text": "校园咖啡厅里到处都是你盈利后得意忘形的笑声呢，久留美。你的止损线设在哪里？"},
					{"side": "p1", "name": "福贺 久留美", "text": "止损？只要浮亏扛过去，汇率总会反弹回来的吧！"},
					{"side": "boss", "name": "小金 萌智子", "text": "……天真。没有纪律的交易者，在 ±2σ 之外只会被市场无情吞噬。让我替市场给你上一课吧。"},
					{"side": "p1", "name": "福贺 久留美", "text": "我绝不会认输！我的判断才没有错！"},
				],
				"post": [
					{"side": "boss", "name": "小金 萌智子", "text": "居然硬生生突破了我的布林带防线……你身上的狂气，有点危险啊。"},
					{"side": "p1", "name": "福贺 久留美", "text": "谢谢你提醒我，萌智子……不过，2,000 万的目标我一步都不会退！"},
				],
			},
			{
				"num": 3, "stage_idx": 2, "title": "第3话 · 歌舞伎町返佣陷阱",
				"boss_id": "yasuko", "boss_title": "暗网返佣教主 · 阿菲酱", "boss_name": "高根 康子",
				"hp_mult": 1.00, "ai_diff": 1, "aura": Color(1.0, 0.24, 0.36),
				"pre": [
					{"side": "boss", "name": "高根 康子", "text": "哟，这不是最近赚了点小钱的久留美嘛～来来，点我博客的专属开户链接，杠杆给你拉到 888 倍哦♪"},
					{"side": "p1", "name": "福贺 久留美", "text": "你就是那个把散户往黑平台里推的返佣博主「阿菲酱」？！那些点差根本是在抢钱！"},
					{"side": "boss", "name": "高根 康子", "text": "哈？大晚上在新宿街头跟我讲正义？给我适可而止吧！看我的常识手刀！"},
				],
				"post": [
					{"side": "boss", "name": "高根 康子", "text": "痛痛痛……你这丫头怎么连我留的陷阱都直接踩爆啊！"},
					{"side": "p1", "name": "福贺 久留美", "text": "谁要靠那种歪门邪道！我要凭自己的实力在正面战场赢回来！"},
				],
			},
			{
				"num": 4, "stage_idx": 4, "title": "第4话 · 非农夜的赌徒修罗场",
				"boss_id": "mebuki", "boss_title": "借贷三阶暴走 · 狂热赌徒", "boss_name": "暴走 芽吹",
				"hp_mult": 1.12, "ai_diff": 1, "aura": Color(1.0, 0.45, 0.14),
				"pre": [
					{"side": "boss", "name": "暴走 芽吹", "text": "哈哈哈哈！卡拉OK酒馆的 K 线大屏全红了！消费贷、信用卡全押空单！黑田火箭筒要发射啦！！"},
					{"side": "p1", "name": "福贺 久留美", "text": "芽吹！你的保证金维持率已经跌破 60% 了，快平仓住手啊！"},
					{"side": "boss", "name": "暴走 芽吹", "text": "少啰嗦！只要这一波砸下去我就彻底翻身！挡我发财路的，连你也一起冲碎！！"},
				],
				"post": [
					{"side": "boss", "name": "山师 芽吹", "text": "呜呜……头好晕……刚才好像借了三家消费金融……久留美救命啊……"},
					{"side": "p1", "name": "福贺 久留美", "text": "真是的……幸好赶在强制平仓前把你打醒了。"},
				],
			},
			{
				"num": 5, "stage_idx": 3, "title": "第5话 · 大手町的绝对理性",
				"boss_id": "mochiko", "boss_title": "金融街女王 · 真·萌智子", "boss_name": "小金 萌智子",
				"hp_mult": 1.22, "ai_diff": 1, "aura": Color(0.32, 0.90, 1.0),
				"pre": [
					{"side": "boss", "name": "小金 萌智子", "text": "大手町金融大厅——这里每天吞吐数兆日元。你一路靠「禁断摊平」赢到这里，其实早就在悬崖边了。"},
					{"side": "p1", "name": "福贺 久留美", "text": "萌智子，就算全世界都说我是赌徒，只要还没爆仓，我就还有 V 形反弹的机会！"},
					{"side": "boss", "name": "小金 萌智子", "text": "既然语言劝不住你，那就让我用全部实力，亲自为你执行「理性止损」吧！"},
				],
				"post": [
					{"side": "boss", "name": "小金 萌智子", "text": "……我输了。去吧，久留美。天台上还有你必须独自跨越的最终心魔。"},
					{"side": "p1", "name": "福贺 久留美", "text": "嗯！无论多大的黑天鹅，我都会正面迎击！"},
				],
			},
			{
				"num": 6, "stage_idx": 5, "title": "最终话 · 瑞郎黑天鹅·宿命天台",
				"boss_id": "kurumi", "boss_title": "FINAL BOSS · 瑞郎黑天鹅心魔", "boss_name": "狂化心魔 久留美",
				"hp_mult": 1.32, "ai_diff": 2, "aura": Color(1.0, 0.14, 0.42),
				"pre": [
					{"side": "boss", "name": "狂化心魔 久留美", "text": "2015 年瑞郎脱钩的噩梦……一亿日元的穿仓追证……你逃得掉吗，另一个我？"},
					{"side": "p1", "name": "福贺 久留美", "text": "心跳已经突破 180 BPM 了……你是被执念和恐惧吞噬的我自己！"},
					{"side": "boss", "name": "狂化心魔 久留美", "text": "加仓！摊平！直到灵魂也一起强制平仓为止——来吧！！"},
					{"side": "p1", "name": "福贺 久留美", "text": "不！我要亲手斩断这场噩梦！接招吧——绝不认输的 V 形反弹！！"},
				],
				"post": [
					{"side": "p1", "name": "福贺 久留美", "text": "结束了……心率慢慢平稳下来了。2,000 万也好、未来也好，我会一步步靠清醒的自己赢回来！"},
					{"side": "p1", "name": "系统提示", "text": "恭喜通关【福贺 久留美】全 6 话剧情！现已永久解锁自由选关模式！"},
				],
			},
		],
	},
	"mochiko": {
		"arc_title": "绝对理性物语 · 打破反向指标诅咒",
		"chapters": [
			{
				"num": 1, "stage_idx": 1, "title": "第1话 · 教科书式的止损",
				"boss_id": "kurumi", "boss_title": "新人死扛散户", "boss_name": "福贺 久留美",
				"hp_mult": 0.78, "ai_diff": 0, "aura": Color(1.0, 0.48, 0.70),
				"pre": [
					{"side": "p1", "name": "小金 萌智子", "text": "久留美，你这单美元日元已经跌破均线了。请立刻止损。"},
					{"side": "boss", "name": "福贺 久留美", "text": "才不要！我现在平仓就真的亏了，我要再扛五分钟！"},
					{"side": "p1", "name": "小金 萌智子", "text": "叹气……看来必须用布林带让你清醒一下了。"},
				],
				"post": [
					{"side": "p1", "name": "小金 萌智子", "text": "记住这次教训，风险控制永远排在盈利前面。"},
					{"side": "boss", "name": "福贺 久留美", "text": "呜……萌智子的远程牵制根本近不了身……"},
				],
			},
			{
				"num": 2, "stage_idx": 4, "title": "第2话 · 无脑多头的狂欢",
				"boss_id": "mebuki", "boss_title": "酒馆满仓多头", "boss_name": "山师 芽吹",
				"hp_mult": 0.90, "ai_diff": 0, "aura": Color(1.0, 0.78, 0.20),
				"pre": [
					{"side": "boss", "name": "山师 芽吹", "text": "萌智子来得正好！我刚刚把下个月房租全砸进英镑多单啦，一起嗨嘛！"},
					{"side": "p1", "name": "小金 萌智子", "text": "……你简直是教科书级别的反面教材。把你的冲动先冷静下来吧。"},
				],
				"post": [
					{"side": "p1", "name": "小金 萌智子", "text": "呼，总算在暴跌前按住了她的下单键。"},
					{"side": "boss", "name": "山师 芽吹", "text": "啊——刚才如果没平仓真的就爆了，谢谢萌智子！"},
				],
			},
			{
				"num": 3, "stage_idx": 2, "title": "第3话 · 流量与真相的博弈",
				"boss_id": "yasuko", "boss_title": "新宿炎上操盘手", "boss_name": "高根 康子",
				"hp_mult": 1.02, "ai_diff": 1, "aura": Color(1.0, 0.24, 0.36),
				"pre": [
					{"side": "boss", "name": "高根 康子", "text": "哎呀，这不是著名「人类反向指标」萌智子小姐嘛～要不要来我博客当嘉宾？"},
					{"side": "p1", "name": "小金 萌智子", "text": "……把「反向指标」四个字收回去，康子。否则今天的新宿街头就是你的止损位。"},
				],
				"post": [
					{"side": "p1", "name": "小金 萌智子", "text": "我的胜率明明很稳定……只是每次大家跟着我做才刚好反转而已。"},
					{"side": "boss", "name": "高根 康子", "text": "切，嘴硬的女人真可怕……"},
				],
			},
			{
				"num": 4, "stage_idx": 0, "title": "第4话 · 指标失灵的深夜",
				"boss_id": "kurumi", "boss_title": "BPM 180 狂化死扛", "boss_name": "狂化 久留美",
				"hp_mult": 1.14, "ai_diff": 1, "aura": Color(1.0, 0.22, 0.56),
				"pre": [
					{"side": "boss", "name": "狂化 久留美", "text": "萌智子……我熬了三天夜了，为什么每次反弹前都把我扫损……"},
					{"side": "p1", "name": "小金 萌智子", "text": "你已经完全陷入情绪化报复交易了！快离开屏幕，强制休市！"},
				],
				"post": [
					{"side": "p1", "name": "小金 萌智子", "text": "睡一觉吧，久留美。市场明天还在。"},
					{"side": "boss", "name": "福贺 久留美", "text": "对不起……萌智子……"},
				],
			},
			{
				"num": 5, "stage_idx": 3, "title": "第5话 · 反向指标的诅咒",
				"boss_id": "mochiko", "boss_title": "金融大厅镜像 · 反向指标", "boss_name": "反向 萌智子",
				"hp_mult": 1.22, "ai_diff": 1, "aura": Color(0.28, 0.94, 1.0),
				"pre": [
					{"side": "boss", "name": "反向 萌智子", "text": "你买多市场就暴跌，你做空市场就暴涨……承认吧，你根本不是什么天才，只是完美的反向指标！"},
					{"side": "p1", "name": "小金 萌智子", "text": "……荒谬。就算统计学偶尔捉弄我，我也绝不会放弃理性！让我彻底击碎这个诅咒！"},
				],
				"post": [
					{"side": "p1", "name": "小金 萌智子", "text": "诅咒已清零。接下来，去天台迎接真正的市场终极考验吧。"},
					{"side": "p1", "name": "小金 萌智子", "text": "布林带，全功率展开。"},
				],
			},
			{
				"num": 6, "stage_idx": 5, "title": "最终话 · 突破 ±3σ 的黎明",
				"boss_id": "kurumi", "boss_title": "FINAL BOSS · 极限黑天鹅", "boss_name": "全仓 久留美",
				"hp_mult": 1.32, "ai_diff": 2, "aura": Color(1.0, 0.35, 0.65),
				"pre": [
					{"side": "boss", "name": "全仓 久留美", "text": "萌智子！理性真的能战胜一切极端行情吗？用你的布林带接住我全部的觉悟吧！"},
					{"side": "p1", "name": "小金 萌智子", "text": "正合我意。在这涉谷夜空下，让我向你证明——绝对理性与均值回归的终极奥义！"},
				],
				"post": [
					{"side": "p1", "name": "小金 萌智子", "text": "胜负已分。不过……偶尔像你这样赌上一切的勇气，我也并不讨厌呢。"},
					{"side": "p1", "name": "系统提示", "text": "恭喜通关【小金 萌智子】全 6 话剧情！现已永久解锁自由选关模式！"},
				],
			},
		],
	},
	"mebuki": {
		"arc_title": "连环杠杆狂想曲 · 赌徒大翻盘",
		"chapters": [
			{
				"num": 1, "stage_idx": 1, "title": "第1话 · 今天一定能翻倍！",
				"boss_id": "mochiko", "boss_title": "冷面劝退好友", "boss_name": "小金 萌智子",
				"hp_mult": 0.78, "ai_diff": 0, "aura": Color(0.68, 0.45, 1.0),
				"pre": [
					{"side": "p1", "name": "山师 芽吹", "text": "萌智子！我研究出必胜法啦！只要每次亏损后把仓位翻倍，总有一把能全赢回来！"},
					{"side": "boss", "name": "小金 萌智子", "text": "那叫马丁格尔自杀策略。在你的本金归零之前，我先没收你的手机。"},
					{"side": "p1", "name": "山师 芽吹", "text": "才不给呢！看我超速突进！！"},
				],
				"post": [
					{"side": "p1", "name": "山师 芽吹", "text": "耶！冲破防线啦！今天果然手气爆棚！"},
					{"side": "boss", "name": "小金 萌智子", "text": "……这丫头的爆发力还真是拿她没办法。"},
				],
			},
			{
				"num": 2, "stage_idx": 0, "title": "第2话 · 杠杆25倍的诱惑",
				"boss_id": "kurumi", "boss_title": "认真盯盘的投资前辈", "boss_name": "福贺 久留美",
				"hp_mult": 0.90, "ai_diff": 0, "aura": Color(1.0, 0.48, 0.70),
				"pre": [
					{"side": "p1", "name": "山师 芽吹", "text": "久留美前辈～别只做 1 手迷你单啦，一起全仓冲进美盘行情才有灵魂嘛！"},
					{"side": "boss", "name": "福贺 久留美", "text": "芽吹，你刚还清上一笔账单怎么又想满仓了！我必须拦住你！"},
				],
				"post": [
					{"side": "p1", "name": "山师 芽吹", "text": "哈哈，攻势如潮！这就是全仓强攻流的速度！"},
					{"side": "boss", "name": "福贺 久留美", "text": "好快的贴身连打……完全喘不过气……"},
				],
			},
			{
				"num": 3, "stage_idx": 4, "title": "第3话 · 酒馆里的黑田火箭筒",
				"boss_id": "yasuko", "boss_title": "煽风点火博主", "boss_name": "高根 康子",
				"hp_mult": 1.02, "ai_diff": 1, "aura": Color(1.0, 0.24, 0.36),
				"pre": [
					{"side": "boss", "name": "高根 康子", "text": "芽吹酱，听说你刚刚在酒馆吹牛说要靠这波行情买豪宅？那先交点返佣费吧～"},
					{"side": "p1", "name": "山师 芽吹", "text": "少看不起我！这一发「黑田火箭筒」保证让你大吃一惊！"},
				],
				"post": [
					{"side": "p1", "name": "山师 芽吹", "text": "哼哼，怎么样，见识到真正赌徒的气魄了吧！"},
					{"side": "boss", "name": "高根 康子", "text": "啧，疯狗一样的压制力，算你狠！"},
				],
			},
			{
				"num": 4, "stage_idx": 2, "title": "第4话 · 歌舞伎町追债夜",
				"boss_id": "mochiko", "boss_title": "年利109.5% · 纪律清算官", "boss_name": "清算 萌智子",
				"hp_mult": 1.14, "ai_diff": 1, "aura": Color(0.55, 0.30, 1.0),
				"pre": [
					{"side": "boss", "name": "清算 萌智子", "text": "山师芽吹，你在新宿街头又想偷偷办第四张信用卡吗？今天绝不放你过去。"},
					{"side": "p1", "name": "山师 芽吹", "text": "呜哇被发现了！但只要冲出这条霓虹街，明天开盘我就一定能翻本！！"},
				],
				"post": [
					{"side": "p1", "name": "山师 芽吹", "text": "呼……差点就被按在街头写检讨书了！"},
					{"side": "boss", "name": "小金 萌智子", "text": "站住，芽吹……你跑不掉的！"},
				],
			},
			{
				"num": 5, "stage_idx": 3, "title": "第5话 · 孤注一掷的满仓冲锋",
				"boss_id": "kurumi", "boss_title": "金融大厅死守 · 狂化久留美", "boss_name": "狂化 久留美",
				"hp_mult": 1.22, "ai_diff": 1, "aura": Color(1.0, 0.28, 0.55),
				"pre": [
					{"side": "boss", "name": "狂化 久留美", "text": "芽吹，你的单子和我的单子正好完全反方向！今天在大手町只能活下来一个！"},
					{"side": "p1", "name": "山师 芽吹", "text": "哇哦！多空终极对决吗？！那我可要把借贷杠杆拉到最满啦！！"},
				],
				"post": [
					{"side": "p1", "name": "山师 芽吹", "text": "赢啦！！空头大获全胜！接下来就剩最后那个幕后黑庄了！"},
					{"side": "boss", "name": "福贺 久留美", "text": "居然连我的升龙都被冲碎了……"},
				],
			},
			{
				"num": 6, "stage_idx": 5, "title": "最终话 · 天台上的最后一张底牌",
				"boss_id": "yasuko", "boss_title": "FINAL BOSS · 暗网黑庄教主", "boss_name": "终极 康子",
				"hp_mult": 1.32, "ai_diff": 2, "aura": Color(1.0, 0.14, 0.28),
				"pre": [
					{"side": "boss", "name": "终极 康子", "text": "没想到你这个爆仓常客竟然能一路杀到涉谷天台。不过，赌徒的结局永远只有一个——归零！"},
					{"side": "p1", "name": "山师 芽吹", "text": "少在那里替我定结局啦！哪怕只剩最后 1% 保证金，我也要用黑田火箭筒把黑庄炸上天！！"},
				],
				"post": [
					{"side": "p1", "name": "山师 芽吹", "text": "大翻盘成功！！今晚请大家去吃最高级烤肉——哎等等，账单怎么又爆了？！"},
					{"side": "p1", "name": "系统提示", "text": "恭喜通关【山师 芽吹】全 6 话剧情！现已永久解锁自由选关模式！"},
				],
			},
		],
	},
	"yasuko": {
		"arc_title": "千万 PV 炎上操盘记 · 阿菲酱逆袭",
		"chapters": [
			{
				"num": 1, "stage_idx": 2, "title": "第1话 · 爆款开户软文诞生",
				"boss_id": "mebuki", "boss_title": "精准流量目标", "boss_name": "山师 芽吹",
				"hp_mult": 0.78, "ai_diff": 0, "aura": Color(1.0, 0.78, 0.20),
				"pre": [
					{"side": "p1", "name": "高根 康子", "text": "哼哼，新宿街头最好钓的大鱼出现啦——只要让芽吹点开我的返佣链接，这个月百万营收稳了！"},
					{"side": "boss", "name": "山师 芽吹", "text": "喂康子！你上次推荐的账户点差宽得离谱，害我瞬间浮亏！还钱来！"},
					{"side": "p1", "name": "高根 康子", "text": "哎呀呀，亏钱怪自己手气不好嘛～给我适可而止吧！"},
				],
				"post": [
					{"side": "p1", "name": "高根 康子", "text": "完美公关！顺便拍张对战视频发博客，PV 又暴涨 50 万♪"},
					{"side": "boss", "name": "山师 芽吹", "text": "可恶……怎么又被她拿去当素材了！"},
				],
			},
			{
				"num": 2, "stage_idx": 1, "title": "第2话 · 常识手刀与反击",
				"boss_id": "kurumi", "boss_title": "正义感爆棚女大生", "boss_name": "福贺 久留美",
				"hp_mult": 0.90, "ai_diff": 0, "aura": Color(1.0, 0.48, 0.70),
				"pre": [
					{"side": "boss", "name": "福贺 久留美", "text": "康子！你怎么在咖啡厅忽悠新生全仓做原油期货啊！快删掉那篇煽动文章！"},
					{"side": "p1", "name": "高根 康子", "text": "哈？成年人自负盈亏懂不懂啊？让我用常识手刀敲醒你这颗天真的脑袋！"},
				],
				"post": [
					{"side": "p1", "name": "高根 康子", "text": "搞定～正义小天使今天也乖乖闭嘴咯。"},
					{"side": "boss", "name": "福贺 久留美", "text": "唔……动作好狡猾……"},
				],
			},
			{
				"num": 3, "stage_idx": 4, "title": "第3话 · 线下散户见面会风波",
				"boss_id": "mochiko", "boss_title": "专业拆台学霸", "boss_name": "小金 萌智子",
				"hp_mult": 1.02, "ai_diff": 1, "aura": Color(0.68, 0.45, 1.0),
				"pre": [
					{"side": "boss", "name": "小金 萌智子", "text": "你这篇所谓「月化300%攻略」的数学期望根本是负的。请向台下散户道歉。"},
					{"side": "p1", "name": "高根 康子", "text": "喂喂，在我的涉谷酒馆见面会拆台可是重罪哦！看招！"},
				],
				"post": [
					{"side": "p1", "name": "高根 康子", "text": "呼，总算保住了全场气氛！学霸真难缠啊……"},
					{"side": "boss", "name": "小金 萌智子", "text": "……卑鄙的游击战术。"},
				],
			},
			{
				"num": 4, "stage_idx": 0, "title": "第4话 · 深夜直播带单翻车",
				"boss_id": "mebuki", "boss_title": "爆仓复仇铁粉", "boss_name": "暴走 芽吹",
				"hp_mult": 1.14, "ai_diff": 1, "aura": Color(1.0, 0.42, 0.14),
				"pre": [
					{"side": "boss", "name": "暴走 芽吹", "text": "阿菲酱！！我跟着你直播间反手做空结果直线暴涨了！！今天不给个说法别想走！！"},
					{"side": "p1", "name": "高根 康子", "text": "都写了「投资有风险」的免责声明了啊！真是的，让我给你强制冷静一下！"},
				],
				"post": [
					{"side": "p1", "name": "高根 康子", "text": "呼……差点就被冲烂直播间了，黑红也是红嘛！"},
					{"side": "boss", "name": "山师 芽吹", "text": "呜呜我的本金……"},
				],
			},
			{
				"num": 5, "stage_idx": 3, "title": "第5话 · 全网炎上危机",
				"boss_id": "mochiko", "boss_title": "金融街合规清算官", "boss_name": "真·萌智子",
				"hp_mult": 1.22, "ai_diff": 1, "aura": Color(0.32, 0.90, 1.0),
				"pre": [
					{"side": "boss", "name": "真·萌智子", "text": "你的所有诱导推广记录我都整理完毕了。高根康子，在大手町接受理性清算吧。"},
					{"side": "p1", "name": "高根 康子", "text": "哼，想封我的号？只要流量还在我手里，谁能让我强制休市！！"},
				],
				"post": [
					{"side": "p1", "name": "高根 康子", "text": "漂亮反杀！接下来，去涉谷天台解决最后一个宿敌吧！"},
					{"side": "boss", "name": "小金 萌智子", "text": "……你的危机公关战斗力确实异于常人。"},
				],
			},
			{
				"num": 6, "stage_idx": 5, "title": "最终话 · 强制休市·天台大清算",
				"boss_id": "kurumi", "boss_title": "FINAL BOSS · 2000万复仇女神", "boss_name": "终极 久留美",
				"hp_mult": 1.32, "ai_diff": 2, "aura": Color(1.0, 0.18, 0.48),
				"pre": [
					{"side": "boss", "name": "终极 久留美", "text": "康子！在这个把无数散户推向深渊的夜空下，今天我要替所有爆仓的人彻底讨回公道！"},
					{"side": "p1", "name": "高根 康子", "text": "哈哈，有趣！那就看看是你的复仇之火更旺，还是我阿菲酱的「强制休市劝退」更锋利吧！！"},
				],
				"post": [
					{"side": "p1", "name": "高根 康子", "text": "呼……赢了！好吧，看在你这么拼命的份上，以后我的博客也老老实实加粗写上「慎用高杠杆」好了♪"},
					{"side": "p1", "name": "系统提示", "text": "恭喜通关【高根 康子】全 6 话剧情！现已永久解锁自由选关模式！"},
				],
			},
		],
	},
}


static func get_campaign(cid: String) -> Dictionary:
	return CAMPAIGNS.get(cid, CAMPAIGNS["kurumi"])


static func get_chapter(cid: String, ch_idx: int) -> Dictionary:
	var chs: Array = get_campaign(cid)["chapters"]
	return chs[clampi(ch_idx, 0, chs.size() - 1)]


static func infer_emotion(text: String, explicit_emotion: String = "") -> String:
	if explicit_emotion != "":
		return explicit_emotion
	for k in ["呜", "等、", "救命", "爆仓", "跌破", "痛", "对不起", "可恶", "唔", "完蛋", "糟了"]:
		if k in text:
			return "panic"
	for k in ["？！", "什么", "居然", "不会吧", "怎么", "难道", "……？", "？"]:
		if k in text:
			return "surprised"
	for k in ["哈哈", "嘿嘿", "耶", "♪", "恭喜", "谢谢", "漂亮", "大获全胜", "搞定", "翻盘", "有趣", "太好了"]:
		if k in text:
			return "happy"
	for k in ["哼", "统计学", "概率", "必胜", "当然", "正合我意", "小菜一碟", "早就", "理性"]:
		if k in text:
			return "chin_up"
	for k in ["绝不", "接招", "少啰嗦", "适可而止", "住手", "讨回", "冲碎", "击碎", "清算", "看招", "！！", "！"]:
		if k in text:
			return "angry"
	return "normal"


static func compute_rank(hp_ratio: float, max_combo: int, perfect_defs: int, elapsed_sec: float) -> String:
	var score := hp_ratio * 55.0 + minf(25.0, float(max_combo) * 4.5) + minf(15.0, float(perfect_defs) * 5.0) + maxf(0.0, 15.0 - elapsed_sec * 0.20)
	if score >= 82.0:
		return "S"
	elif score >= 64.0:
		return "A"
	elif score >= 44.0:
		return "B"
	return "C"


static func _rank_order(r: String) -> int:
	match r:
		"S": return 4
		"A": return 3
		"B": return 2
		"C": return 1
		_: return 0


static func load_progress() -> Dictionary:
	var base := {}
	for cid in FighterData.ROSTER_IDS:
		base[cid] = {"next_chapter": 0, "cleared": false, "grades": {}}
	if FileAccess.file_exists(SAVE_PATH):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
		if parsed is Dictionary:
			for cid in FighterData.ROSTER_IDS:
				if parsed.has(cid) and parsed[cid] is Dictionary:
					base[cid]["next_chapter"] = clampi(int(parsed[cid].get("next_chapter", 0)), 0, 5)
					base[cid]["cleared"] = bool(parsed[cid].get("cleared", false))
					var g = parsed[cid].get("grades", {})
					base[cid]["grades"] = g if g is Dictionary else {}
	return base


static func save_chapter_clear(cid: String, ch_idx: int, grade: String = "A") -> Dictionary:
	var prog := load_progress()
	if not prog.has(cid):
		prog[cid] = {"next_chapter": 0, "cleared": false, "grades": {}}
	var grades: Dictionary = prog[cid].get("grades", {})
	var k := str(ch_idx)
	var prev := str(grades.get(k, ""))
	if _rank_order(grade) >= _rank_order(prev):
		grades[k] = grade
	prog[cid]["grades"] = grades
	if ch_idx >= 5:
		prog[cid]["cleared"] = true
		prog[cid]["next_chapter"] = 0
	else:
		prog[cid]["next_chapter"] = maxi(int(prog[cid]["next_chapter"]), ch_idx + 1)
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(prog, "  "))
	return prog
