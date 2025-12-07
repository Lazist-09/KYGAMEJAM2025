# res://data/DebateData.gd
extends Resource
class_name DebateData

const EVIDENCE_ITEMS = {
	"noob_tutorial":{
		"name": "菜鸟手册",
		"description":"这是一篇给新人的细则。\n
		1.wasd学会走路跳跃，shift冲刺鼠标左键攻击右键放技能，当然，你想用上下左右也不是不行，不过会不太顺手\n
		2.心境在宿主受害的情况下是破碎的，你的每次路线可能遇到的都不一样\n
		3.部分区域需要我们塔桥连线，从这边的电源通过节点传点传到那边的电源，按E配合鼠标射出节点\n 
		4.部分区域有吸收了思绪碎片的怪物，与普通的它们不同，它们更加强大\n
		5.不要小瞧思绪碎片，它是宿主的一部分记忆，有助于帮助你救出宿主\n
		6.按Q拿出菜鸟手册，按F进行互动，我们会实时记录你有的思绪碎片，你随时可以来观看\n
		7.我们遇见的心境一般都是破碎的，砖缝之间可能有亚空间导致节点摆不正无法连接，建议F回收重放\n",
		
		"image_path": "res://assets/ui/noob_tutorial.png"
	},
	
	"friendship_flower": {
		"name": "爱之花",
		"description": "一朵在心灵迷宫边缘悄然生长的小花，花瓣上还沾着露水。它并非真实存在，而是主角在探索少女内心时，从她童年记忆的缝隙中拾取到的象征——那是她曾渴望却从未真正拥有的事物。",
		"image_path": "res://assets/ui/friendship_flower.png"
	},
	"diary_remnant": {
		"name": "日记残骸",
		"description": "一本被火焰吞噬大半的日记本，仅存的几页上布满同学的恶意涂鸦：‘怪物’‘去死吧’‘没人爱你’……但字迹下方，仍能看出少女用颤抖的笔迹写下的日记：’外婆说不会再让他们欺负我了，过几天就接我走‘。",
		"image_path": "res://assets/ui/diary_remnant.png"
	},
	"charred_talisman": {
		"name": "烧焦的木牛护身符",
		"description": "一枚严重碳化的木雕护身符，——这是外婆亲手为少女雕刻的生日礼物，她一直贴身佩戴，在前来接少女离开的那天，少女将护身符为她带上。‘不管怎么样我会救你的，孩子...’",
		"image_path": "res://assets/ui/charred_talisman.png"
	}
}

const DEBATE_SEGMENTS = [
	{
		"segment_id": 1,
		"time_limit": 30.0,
		"lines": [
			{"speaker": "Boss", "text": "你是谁？为什么会在这里？", "has_keyword": false},
			{"speaker": "Hero", "text": "我是来带你出去的。", "has_keyword": false},
			{"speaker": "Boss", "text": "出去？[color=#8B0000][url=k1]为什么[/url][/color]要出去？", "has_keyword": true, "keyword_tag": "k1"},
			{"speaker": "Hero", "text": "发生了什么？能和我聊聊吗？", "has_keyword": false},
			{"speaker": "Boss", "text": "[color=#8B0000][url=k2]为什么[/url][/color]要和你说？", "has_keyword": true, "keyword_tag": "k2"},
			{"speaker": "Boss", "text": "[color=#8B0000][url=kt1]你是谁？[/url][/color]怎么找到我的？", "has_keyword": true, "keyword_tag": "kt1"}
		],
		"keyword_options": {
			"kt1": [
				{"text": "我是来带你出去的", "correct": false, "type": "OPTION"},
				{"text": "我是来和你交朋友的", "correct": true, "type": "EVIDENCE", "evidence_id": "friendship_flower",
				"prompt_lines": [
						{"speaker": "Hero", "text": "请不要带有敌意"},
						{"speaker": "Hero", "text": "这是我的一点心意"}
					]
					},
				{"text": "我是顺着你的心灵来到这里的", "correct": false, "type": "OPTION"},
				{"text": "我只是想带你走出这个房间", "correct": false, "type": "OPTION"}
			],
			"k1": [
				{"text": "不出去就会死在这里", "correct": false, "type": "OPTION"},
				{"text": "出去是为了你好", "correct": false, "type": "OPTION"}
			],
			"k2": [
				{"text": "因为我是你的恋人", "correct": false, "type": "OPTION"},
				{"text": "因为我是来拯救你的", "correct": false, "type": "OPTION"}
			]
		},
		"failure_lines": [
			{"speaker": "Boss", "text": "你好烦啊，在说些什么疯话，我不想出去和你有关系吗？"},
			{"speaker": "Hero", "text": "(感觉对我的敌意很大啊，要不先拿出一些诚意，取得她的信任吧)"}
		],
		"success_lines": [
			{"speaker": "Boss", "text": "你怎么会有这个？"},
			{"speaker": "Hero", "text": "顺着你的心灵来到这里的路上，我看到了它，我想你会喜欢。"},
			{"speaker": "Boss", "text": "你究竟是谁？"},
			{"speaker": "Hero", "text": "我只是你心灵的路人，但是想要带你走出这个房间。"},
			{"speaker": "Hero", "text": "能和我讲讲发生了什么吗？为什么不愿意出去？"}
		]
	},
	{
		"segment_id": 2,
		"time_limit": 30.0,
		"lines": [
			{"speaker": "Boss", "text": "……", "has_keyword": false},
			{"speaker": "Boss", "text": "我杀死了我的父母，不小心点燃了屋子。", "has_keyword": false},
			{"speaker": "Boss", "text": "我很爱我的父母，我接受不了[color=#8B0000][url=k1]这样的现实[/url][/color]。", "has_keyword": true, "keyword_tag": "k1"},
			{"speaker": "Hero", "text": "原来是这样吗？", "has_keyword": false},
			{"speaker": "Boss", "text": "是的，我和父母住在一起。我们过着[color=#8B0000][url=kt2]幸福美满[/url][/color]的生活", "has_keyword": true, "keyword_tag": "kt2"},
			{"speaker": "Boss", "text": "直到那场火灾……", "has_keyword": false}
		],
		"keyword_options": {
			"kt2": [
				{"text": "相信她的话", "correct": false, "type": "OPTION"},
				{"text": "真的是幸福美满吗？", "correct": true, "type": "OPTION"},
				{"text": "你和父母一定很相爱吧", "correct": false, "type": "OPTION"},
				{"text": "能和父母住在一起真好", "correct": false, "type": "OPTION"}
			],
			"k1": [
				{"text": "仅仅是这样吗？", "correct": false, "type": "OPTION"},
				{"text": "是因为父母的离去吗？", "correct": false, "type": "OPTION"}
			]
		},
		"failure_lines": [
			{"speaker": "Hero", "text": "(这样说合适吗？)"},
			{"speaker": "Hero", "text": "(总感觉有些地方和我收集到的情报不对，需要再仔细想想)"}
		],
		"success_lines": [
			{"speaker": "Hero", "text": "我记得你和父母的关系好像不是很好吧，怎么算是幸福美满呢？"},
			{"speaker": "Boss", "text": "啊……是的，因为这个，我准备那天就搬走的，和外婆一起。外婆一直很宠我。"}
		]
	},
	{
		"segment_id": 3,
		"time_limit": 30.0,
		"lines": [
			{"speaker": "Boss", "text": "那天我们一起去我父母家，外婆和父母在聊天，我在阁楼里收拾东西"},
			{"speaker": "Boss", "text": "我想收拾好东西就走，但是在看朋友送的东西的时候，[color=#8B0000][url=kt3]不小心[/url][/color]点燃了他们送的火柴...", "has_keyword": true, "keyword_tag": "kt3"},
			{"speaker": "Boss", "text": "火柴点燃了我的书本，然后蔓延到窗帘，我太慌乱没能及时扑灭"},
			{"speaker": "Boss", "text": "我真的不是故意的……"},
			{"speaker": "Boss", "text": "对不起………………"}
		],
		"keyword_options": {
			"kt3": [
				{"text": "不小心也没办法", "correct": false, "type": "OPTION"},
				{"text": "火真的是不小心点燃的吗？", "correct": true, "type": "EVIDENCE", "evidence_id": "diary_remnant","prompt_lines":[
					{"speaker": "Hero", "text": "火真的是源自于意外吗？"},
					{"speaker": "Boss", "text": "啊...我记得好像是..."}
				]},
				{"text": "慌乱的时候谁都会犯错", "correct": false, "type": "OPTION"},
				{"text": "火势太大，不是你的错", "correct": false, "type": "OPTION"}
			]
		},
		"failure_lines": [
			{"speaker": "Hero", "text": "这样做合适吗？"},
			{"speaker": "Hero", "text": "(总感觉有些地方和我收集到的情报不对，需要再仔细想想)"}
		],
		"success_lines": [
			{"speaker": "Hero", "text": "你是在烧掉被同学乱涂乱画的日记本吧"},
			{"speaker": "Boss", "text": "！？"},
			{"speaker": "Boss", "text": "......"},
			{"speaker": "Boss", "text": "......"},
			{"speaker": "Boss", "text": "......"},
			{"speaker": "Boss", "text": "似乎...是的"}
		]
	},
	{
		"segment_id": 4,
		"time_limit": 40.0,
		"lines": [
			{"speaker": "Boss", "text": "我害怕外婆看到那些，她看到的话一定会很伤心吧","has_keyword": false},
			{"speaker": "Boss", "text": "她平时一直很宠我，就算父母对我态度不好也会护着我。","has_keyword": false},
			{"speaker": "Boss", "text": "幸好她活下来了，不然我想不出来接下来的生活怎么过下去","has_keyword": false},
			{"speaker": "Hero", "text": "所以火灾就是原因吗？","has_keyword": false},
			{"speaker": "Boss", "text": "是的，所以我想我是接受不了[color=#8B0000][url=kt4]自己失手杀死了自己的父母[/url][/color]吧。", "has_keyword": true, "keyword_tag": "kt4"}
		],
		"keyword_options": {
			"kt4": [
				{"text": "真的是失手吗？", "correct": false, "type": "OPTION"},
				{"text": "也许不是父母", "correct": true, "type": "EVIDENCE", "evidence_id": "charred_talisman","prompt_lines":[
					{"speaker": "Hero", "text": "外婆真的还活着吗？"},
					{"speaker": "Boss", "text": "你什么意思？"}
				]},
				{"text": "至少外婆还活着，你要为她坚强", "correct": false, "type": "OPTION"},
				{"text": "你已经尽力救他们了", "correct": false, "type": "OPTION"}
			]
		},
		"failure_lines": [
			{"speaker": "Hero", "text": "事实应该不是这样的，真相究竟如何？"},
			{"speaker": "Hero", "text": "(总感觉有些地方和我收集到的情报不对，她接受不了的真的只是火灾吗？这段对话需要再仔细想想)"}
		],
		"success_lines": [
			{"speaker": "Hero", "text": "外婆的护身符都已经烧焦了……"},
			{"speaker": "Boss", "text": "不！外婆一定还活着！"}
		]
	},
	{
		"segment_id": 5,
		"time_limit": 60.0,
		"lines": [
			{"speaker": "Boss", "text": "外婆那么好，她那么爱我……"},
			{"speaker": "Hero", "text": "可是……"},
			{"speaker": "Boss", "text": "不会的！不然的话不就是我害死了外婆吗？"},
			{"speaker": "Boss", "text": "qwq"},
			{"speaker": "Hero", "text": "我想你已经面对了现实。"},
			{"speaker": "Boss", "text": "为什么……为什么要来打破我的幻想"},
			{"speaker": "Boss", "text": "为什么要提醒我这些！"},
			{"speaker": "Boss", "text": "为什么要逼迫我面对现实！"},
			{"speaker": "Boss", "text": "我现在[color=#8B0000][url=kt5]一无所有[/url][/color]了！", "has_keyword": true, "keyword_tag": "kt5"},
			{"speaker": "Hero", "text": "……"},
			{"speaker": "Hero", "text": "人不能一味的沉浸在过去之中"},
			{"speaker": "Hero", "text": "应该面对生活了，生活仍要继续，不是吗？"},
			{"speaker": "Boss", "text": "怎么可能？我不接受！"}
		],
		"keyword_options": {
			"kt5": [
				{"text": "一无所有也不算什么！", "correct": false, "type": "OPTION"},
				{"text": "你并不是一无所有!", "correct": true, "type": "OPTION"},
				{"text": "生活仍要继续，不是吗？", "correct": false, "type": "OPTION"},
				{"text": "人不能一味沉浸在过去", "correct": false, "type": "OPTION"}
			]
		},
		"failure_lines": [
			{"speaker": "Boss", "text": "你又懂什么！你又不是我！"},
			{"speaker": "Hero", "text": "(人确实无法确切的感同身受)"},
			{"speaker": "Hero", "text": "(也许我需要换位思考，弥补她所需要的，让她接受现实，即使是谎言！)"}
		],
		"success_lines": [
			{"speaker": "Boss", "text": "那你说我还剩下什么？"}
		]
	},
	{
		"segment_id": 6,
		"time_limit": 999.0,
		"lines": [
			{"speaker": "Hero", "text": "一个健康的身体"},
			{"speaker": "Hero", "text": "一个聪明的头脑"},
			{"speaker": "Hero", "text": "一个愿意走进你心灵"},
			{"speaker": "Hero", "text": "倾听你，理解你，帮助你的朋友"},
			{"speaker": "Hero", "text": "你愿意……"},
			{"speaker": "Hero", "text": "[color=#8B0000][url=k1]和我成为朋友[/url][/color]吗？", "has_keyword": true, "keyword_tag": "k1"},
			{"speaker": "Boss", "text": "?！"},
			{"speaker": "Boss", "text": "不知所措"},
			{"speaker": "Boss", "text": "我……我真的可以相信你吗？"},
			{"speaker": "Hero", "text": "当然，我的朋友"},
			{"speaker": "Hero", "text": "她扑了上来，抱住了我痛哭起来"},
			{"speaker": "Boss", "text": "谢……[color=#8B0000][url=kt6]谢谢你[/url][/color]", "has_keyword": true, "keyword_tag": "kt6"}
		],
		"keyword_options": {
			"kt6": [
				{"text": "走吧，我们一起.", "correct": true, "type": "OPTION"}
			],
			"k1": [
				{"text": "和我成为恋人", "correct": false, "type": "OPTION"},
				{"text": "和我成为搭档", "correct": false, "type": "OPTION"},
				{"text": "一个愿意走进你心灵的人", "correct": false, "type": "OPTION"},
				{"text": "我会一直陪着你", "correct": false, "type": "OPTION"}
			]
		},
		"failure_lines": [
			{"speaker": "Hero", "text": "请输入文本：（"}
		],
		"success_lines": [
			{"speaker": "Boss", "text": "擦了擦眼泪"},
			{"speaker": "Boss", "text": "嗯！"},
			{"speaker": "System", "text": "Win！！！！！"}
		]
	}
]
