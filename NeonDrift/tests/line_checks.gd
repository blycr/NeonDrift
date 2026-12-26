extends Node

# Keyboard takes at 60 physics ticks per second. Only the clock can dispatch
# inputs. No reading traffic, suggested lines, distance or upcoming hazards.
var mode: String
var g
var chapter := 0
var tick := 0
var keys := {}
var replay_gas:=false
var failures := 0
var flying := false
var takeoffs := 0
var rails := 0
var releases := 0
var last_landing := -200
var prev_lock := 0.
var landed_hits := 0
var original_music := true
var end_chapter := 4
var sky_sign:=0.
var inverted_time:=0
var rolled_back:=false
var previous_view:=Basis.IDENTITY
var max_view_step:=0.
var screen_alignment:=1.
var branch_exits:=0
var on_arm:=false
var signs:=Vector2.ZERO
var overhead_ticks:=0
var overhead_field:={}
var road_reel:=false
var clip:=0
var charged_ticks:=0
var draft_ticks:=0
var wet_ticks:=0
var pad_ticks:=0
const CLIPS:=["line_tide","line_delivery","line_pack","line_rain"]
const DURATIONS:=[656,425,463,565]
const REEL_STARTS := [3600.,11500.,24480.,35145.,40000.]
const REEL_LENGTHS := [814,608,552,690,640]
const REEL_INPUTS := [
	"W36-848 A110-126 N182 N368 D440-476 N589 A734-754",
	"W0-640 D65-84 N264",
	"W0-594 D56-68 N210 A283-300 D368-397",
	"W0-720 D82-122 A285-318 N296 D396-403 A438-452 D518-538 A570-594 D625-650",
	"W0-675 A481-501"
]
const BUTTONS := {"A":KEY_A,"D":KEY_D,"N":KEY_SPACE,"W":KEY_W,"S":KEY_S}
const RIVER_ENTRY:=" D82-122 A285-318 N296 D396-403 A438-452 D518-538 A570-594 D625-650 A659-672 D685-745"
const TAKES := [
	"W0-18300 N117-118 A180-186 N246-247 D288-294 D300-306 A366-372 N381-382 N437-438 A492-498 A504-510 A588-606" +
		" N609-610 A612-618 N658-659 D696-720 N723-724 A732-738 N788-789 D822-828 D834-840 N853-854 A840-858 D858-870" +
		" A894-900 N918-919 A918-924 A966-978 N983-984 D1026-1032 N1048-1049 N1113-1114 N1178-1179 N1243-1244 N1308-1309" +
		" N1373-1374 N1438-1439 N1503-1504 A1566-1572 D1662-1668 D1710-1716 D1800-1806 N1874-1875 A1902-1914 N1913-1914" +
		" N1969-1970 A2004-2010 N2034-2035 A2022-2046 A2064-2070 A2076-2082 N2099-2100 D2082-2106 D2112-2130 N2164-2165" +
		" A2196-2208 N2229-2230 D2262-2268 D2292-2298 A2310-2322 N2332-2333 D2334-2346 A2358-2364 A2370-2376 N2397-2398" +
		" D2376-2400 A2412-2424 A2448-2454 N2462-2463 N2527-2528 N2592-2593 A2616-2622 N2657-2658 N2722-2723 D2742-2754" +
		" N2787-2788 D2838-2850 N2852-2853 N2909-2910 A2952-2964 D2976-2988 D3036-3048 N3058-3059 A3084-3090 A3108-3120" +
		" N3125-3126 D3162-3168 N3190-3191 D3204-3210 N3255-3256 D3264-3270 N3320-3321 N3387-3388 D3420-3426 N3452-3453" +
		" N3517-3518 N3582-3583 A3588-3594 A3630-3636 N3649-3650 D3672-3684 N3714-3715 N3779-3780 N3844-3845 A3840-3846" +
		" A3864-3876 A3906-3918 N3926-3927 D3942-3954 D3960-3966 N3991-3992 D3984-4002 D4020-4026 N4056-4057 A4092-4110" +
		" N4123-4124 D4164-4170 N4188-4189 N4261-4262 A4284-4290 N4336-4337 N4378-4379 D4380-4392 N4443-4444 A4494-4506" +
		" N4510-4511 D4566-4572 N4575-4576 D4596-4614 N4640-4641 A4674-4686 N4705-4706 A4746-4752 N4770-4771 A4776-4782" +
		" N4835-4836 N4902-4903 A4932-4944 N4967-4968 D5004-5010 D5028-5040 N5050-5051 D5046-5052 A5064-5070 D5112-5118" +
		" D5124-5130 N5137-5138 A5130-5148 D5148-5154 N5202-5203 N5269-5270 D5298-5304 A5304-5328 D5328-5334 N5334-5335" +
		" N5399-5400 A5424-5430 N5464-5465 D5496-5526 N5529-5530 A5532-5538 D5604-5610 N5652-5653 D5676-5688 A5724-5730" +
		" N5777-5778 A5778-5808 N5818-5819 D5856-5862 N5883-5884 A5922-5928 N5948-5949 N6013-6014 A6042-6048 N6078-6079" +
		" A6060-6096 D6132-6138 N6143-6144 N6208-6209 D6204-6210 D6240-6246 N6273-6274 A6312-6318 N6338-6339 N6403-6404" +
		" D6354-6420 D6426-6432 N6468-6469 A6492-6498 N6533-6534 A6564-6570 N6598-6599 N6663-6664 A6648-6702 N6728-6729" +
		" D6780-6786 N6793-6794 D6810-6816 N6858-6859 A6888-6894 N6923-6924 D6930-6966 A6966-6972 N6988-6989 D7038-7044" +
		" N7053-7054 D7110-7116 N7118-7119 A7158-7176 N7183-7184 A7182-7188 N7248-7249 N7313-7314",
	"W0-18300 N86-87 D108-114 N128-129 A174-180 A186-192 D192-210 A216-228 D282-294 N303-304 A324-330 N370-371 A390-396" +
		" N435-436 D462-468 N502-503 N567-568 N632-633 D630-648 N699-700 A696-714 N764-765 D762-780 N829-830 A846-864" +
		" N896-897 D924-948 N961-962 A978-990 N1028-1029 A1026-1038 D1050-1062 A1074-1080 N1093-1094 N1158-1159 N1223-1224" +
		" N1288-1289 N1353-1354 A1374-1380 N1478-1479 D1500-1524 N1550-1551 A1578-1602 N1617-1618 N1682-1683 D1716-1740" +
		" N1752-1753 A1776-1800 N1802-1803 A1836-1842 N1867-1868 D1908-1920 N1932-1933 A1974-1992 N1999-2000 N2064-2065" +
		" D2082-2130 N2131-2132 A2154-2166 A2178-2196 N2198-2199 N2263-2264 N2328-2329 N2393-2394 N2458-2459 A2472-2478" +
		" N2525-2526 D2550-2556 N2590-2591 D2628-2640 N2655-2656 N2720-2721 N2787-2788 A2844-2850 N2852-2853 A2886-2892" +
		" N2917-2918 D2952-2958 D2964-2970 N2984-2985 A2970-2988 D2994-3006 N3049-3050 A3084-3102 N3116-3117 D3114-3120" +
		" N3181-3182 N3246-3247 D3288-3294 D3300-3306 N3311-3312 A3306-3318 D3330-3336 D3342-3348 A3348-3378 N3383-3384" +
		" D3390-3396 A3414-3420 D3438-3462 N3467-3468 D3474-3480 N3532-3533 A3546-3564 N3599-3600 A3612-3618 N3664-3665" +
		" D3672-3678 N3731-3732 D3750-3756 A3762-3768 N3796-3797 N3861-3862 D3876-3882 N3926-3927 N3993-3994 N4058-4059" +
		" A4092-4104 N4123-4124 A4164-4182 N4188-4189 D4230-4242 N4253-4254 D4266-4284 N4320-4321 N4387-4388 N4452-4453" +
		" D4476-4482 N4517-4518 A4554-4566 N4584-4585 D4596-4602 N4649-4650 D4662-4668 N4714-4715 D4692-4728 N4779-4780" +
		" A4782-4806 N4844-4845 D4896-4908 N4909-4910 A4932-4938 A4944-4950 D4950-4962 D4974-4980 D4986-4992 A4992-5016" +
		" A5028-5034 D5034-5040 D5046-5052 N5059-5060 A5052-5070 D5082-5094 N5124-5125 N5191-5192 A5214-5220 N5256-5257" +
		" A5262-5268 N5323-5324 D5340-5346 N5388-5389 A5442-5454 N5453-5454 A5466-5472 N5555-5556 D5694-5700 N5728-5729" +
		" N5776-5777 N5841-5842 A5862-5868 N5908-5909 D5910-5928 N5973-5974 A6006-6024 N6040-6041 N6105-6106 D6108-6126" +
		" A6132-6144 N6170-6171 D6198-6204 N6235-6236 D6228-6240 A6276-6282 N6300-6301 N6365-6366 A6318-6378 A6390-6402" +
		" N6430-6431 D6438-6444 N6495-6496 D6510-6516 D6546-6552 N6560-6561 D6558-6564 A6564-6582 N6625-6626 D6588-6654" +
		" N6690-6691 N6755-6756 N6820-6821 A6804-6840 N6885-6886 N6950-6951 N6997-6998 N7019-7020 D6996-7026 N7266-7267" +
		" A7266-7314 N7406-7407 D7452-7458 A7524-7530 A7602-7608 N7706-7707 A7710-7716 N7842-7843 D7842-7878 A7890-7902" +
		" D7938-7944 D7998-8004 D8064-8070 N8141-8142 D8160-8166 N8208-8209 A8226-8232 N8273-8274 A8280-8316 A8322-8328" +
		" N8338-8339 N8403-8404 N8468-8469 N8533-8534",
	"W0-18300 N86-87 A84-90 A96-102 A120-132 N178-179 D180-198 D282-288 D294-318 A366-372 N417-418 A432-462 N467-468" +
		" A540-546 D606-612 N682-683 D684-696 A720-732 A858-870 N917-918 N982-983 A984-1008 D1026-1038 N1047-1048 N1112-1113" +
		" D1086-1122 A1128-1140 N1179-1180 A1170-1188 N1244-1245 A1230-1260 D1272-1284 N1309-1310 D1338-1362 N1374-1375" +
		" D1392-1416 A1434-1440 N1439-1440 N1504-1505 N1569-1570 A1578-1626 N1634-1635 D1662-1716 A1764-1806 N1886-1887" +
		" D1902-1950 A2034-2058 A2106-2130 N2132-2133 N2171-2172 D2190-2214 N2224-2225 N2289-2290 N2682-2683 N2724-2725" +
		" N2853-2854 N2907-2908 N2946-2947 A2982-2994 N2999-3000 D3054-3060 N3064-3065 A3096-3102 N3129-3130 A3156-3162" +
		" N3196-3197 A3192-3198 D3198-3222 N3261-3262 N3326-3327 A3306-3330 D3354-3360 N3391-3392 A3402-3408 N3456-3457" +
		" D3468-3474 A3504-3510 N3523-3524 D3546-3558 N3588-3589 A3606-3636 N3653-3654 N3718-3719 D3714-3738 N3783-3784" +
		" D3816-3828 D3834-3840 A3852-3858 A3864-3870 D3870-3882 A3900-3906 A3912-3918 N3925-3926 D3918-3936 A3942-3954" +
		" D3960-3966 D3972-3978 A3978-3990 N3990-3991 D4002-4014 N4055-4056 A4062-4080 N4120-4121 D4146-4152 N4187-4188" +
		" N4252-4253 A4260-4266 N4318-4319 A4320-4344 N4377-4378 D4386-4410 A4416-4434 D4476-4482 N4520-4521 D4536-4548" +
		" A4560-4566 N4569-4570 N4634-4635 D4662-4692 N4701-4702 N4766-4767 A4770-4794 N4833-4834 N4898-4899 A4896-4908" +
		" D4944-4950 N4963-4964 A4980-4986 N5028-5029 D5034-5046 N5095-5096 A5094-5100 D5100-5124 N5160-5161 A5202-5226" +
		" N5225-5226 N5290-5291 D5292-5298 D5304-5310 A5310-5328 D5334-5346 A5376-5382 A5388-5394 D5394-5412 N5412-5413" +
		" A5418-5424 A5442-5466 N5477-5478 D5472-5484 N5542-5543 D5550-5580 N5607-5608 D5634-5640 N5674-5675 N5739-5740" +
		" A5748-5760 N5804-5805 D5814-5838 N5856-5857 A5874-5892 D5964-5976 N5988-5989 N6010-6011 N6032-6033 A6048-6054" +
		" D6102-6108 D6174-6180 N6195-6196 D6234-6240 N6258-6259 A6282-6288 N6323-6324 N6388-6389 A6456-6462 D6522-6528" +
		" D6624-6630 N6687-6688 A6702-6708 A6846-6852 A6858-6864 D6864-6882 A6882-6888 N6955-6956 D6972-6978 A7062-7074" +
		" D7104-7110 D7164-7170 A7242-7248 N7287-7288 A7416-7422 D7500-7506 D7578-7584 A7650-7656 N7659-7660 A7722-7728" +
		" D7800-7806 D7878-7884 N7944-7945 A7956-7962 D8034-8040 D8064-8070 A8124-8130 A8178-8184 A8244-8250 A8256-8262" +
		" D8262-8280 A8286-8298 N8308-8309",
	"W0-18300 N86-87 D96-102 A102-120 N128-129 A162-174 N194-195 D186-228 D240-246 N278-279 A300-318 N336-337 A360-366" +
		" A384-390 N401-402 D426-438 D462-468 N468-469 N535-536 N600-601 A594-612 D624-648 N665-666 A684-696 A702-708" +
		" A714-720 N730-731 D720-750 A756-762 N795-796 N860-861 N925-926 N990-991 N1055-1056 N1120-1121 A1128-1134" +
		" N1190-1191 N1255-1256 D1260-1278 N1320-1321 N1384-1385 A1374-1398 N1434-1435 D1464-1470 A1512-1536 D1554-1560" +
		" D1572-1578 N1586-1587 D1590-1602 N1625-1626 D1638-1656 N1695-1696 N1762-1763 D1764-1782 A1788-1794 N1827-1828" +
		" D1824-1836 D1860-1866 A1866-1884 N1892-1893 N1957-1958 D1986-2004 A2004-2010 N2022-2023 A2070-2088 N2089-2090" +
		" D2112-2136 N2154-2155 N2219-2220 A2220-2244 N2284-2285 N2349-2350 N2414-2415 D2430-2436 A2472-2478 N2479-2480" +
		" A2484-2490 D2490-2502 D2514-2520 D2526-2532 N2544-2545 A2532-2562 D2568-2580 D2592-2598 D2604-2610 N2609-2610" +
		" A2610-2622 D2634-2646 N2673-2674 N2738-2739 D2772-2778 N2811-2812 A2844-2850 N2905-2906 N2943-2944 D2946-2952" +
		" N2965-2966 A3012-3018 N3072-3073 N3139-3140 A3210-3216 N3280-3281 D3378-3384 D3396-3402 N3428-3429 N3472-3473" +
		" D3468-3486 N3537-3538 A3552-3576 N3604-3605 N3669-3670 D3678-3684 N3736-3737 A3756-3762 N3801-3802 D3810-3816" +
		" N3866-3867 D3876-3894 A3900-3912 N3931-3932 N3996-3997 N4063-4064 D4080-4092 A4104-4122 N4129-4130 A4140-4158" +
		" D4182-4188 D4194-4200 A4200-4224 D4230-4236 D4242-4248 N4255-4256 A4248-4260 D4272-4284 N4320-4321 N4387-4388" +
		" N4452-4453 D4458-4470 N4517-4518 A4530-4536 D4548-4554 N4582-4583 D4602-4608 N4649-4650 D4656-4668 N4714-4715" +
		" N4779-4780 A4806-4812 A4854-4866 N4889-4890 D4908-4914 N4932-4933 A4944-4962 N4997-4998 D4998-5004 N5064-5065" +
		" D5052-5070 N5129-5130 N5196-5197 N5261-5262 A5274-5286 N5326-5327 D5340-5352 N5391-5392 A5394-5400 N5456-5457" +
		" A5460-5478 D5490-5496 N5521-5522 N5586-5587 N5653-5654 D5658-5664 D5676-5688 A5718-5742 D5754-5760 D5802-5814" +
		" D5820-5832 N5839-5840 D5838-5844 N5904-5905 A5910-5934 N5971-5972 A5994-6018 N6036-6037 D6030-6042 A6102-6108" +
		" N6134-6135 D6150-6180 N6202-6203 A6198-6216 N6267-6268 D6216-6276 N6332-6333 N6397-6398 A6378-6408 D6438-6444" +
		" D6450-6456 N6462-6463 A6456-6528 N6527-6528 N6592-6593 D6612-6618 N6657-6658 D6678-6684 D6690-6696 A6696-6702" +
		" D6708-6714 N6722-6723 D6720-6726 A6726-6756 A6762-6774 N6787-6788 D6774-6834 N6852-6853 D6852-6858 N6917-6918" +
		" A6948-6960 A6966-6978 N6982-6983 A6984-6990 A6996-7002 D7002-7026 D7032-7044 N7047-7048 A7050-7110 N7112-7113" +
		" N7177-7178 D7176-7182 N7242-7243 D7272-7296 N7307-7308 D7302-7314 A7350-7356 A7362-7368 N7372-7373 N7437-7438" +
		" D7368-7440 N7502-7503 N7567-7568 A7614-7620 A7626-7632 N7632-7633 D7632-7644 A7656-7662 N7697-7698 D7686-7704" +
		" A7704-7728 A7734-7740 N7762-7763 N7827-7828 N7892-7893 N7957-7958",
	"W0-18300 A426-444 N777-778 D876-894 D1032-1050 N1219-1220 A1320-1338 D1344-1350 D1356-1362 A1362-1374 A1530-1536" +
		" A1542-1548 D1548-1560 A1668-1686 A1818-1842 D1854-1860 N2057-2058 D2196-2208 D2442-2496 A2712-2748 A2928-2952" +
		" D3192-3252 A3480-3510 N4014-4015 A4266-4308 N4466-4467 D4566-4602 A4608-4620 D4776-4782 D4788-4794 A4794-4812" +
		" D4818-4824 D4914-4932 N5228-5229 A5370-5388 N5531-5532 N5783-5784 N6038-6039 N6301-6302 N6601-6602 A6870-6912" +
		" D6930-7008 A7062-7116 N7184-7185 D7284-7302 D7350-7368 N7600-7601 A7638-7662"
]

func _ready() -> void:
	g=get_parent()
	set_physics_process(false)
	call_deferred("_begin")

func _begin() -> void:
	if mode=="line_traffic":
		g.set_physics_process(false)
		_strip_traffic()
		print("STRIP TRAFFIC failures=",failures)
		get_tree().quit(failures)
		return
	if mode=="line_bands":
		g.set_physics_process(false)
		_bands()
		print("BAND CHECK failures=",failures)
		get_tree().quit(failures)
		return
	if mode=="line_events":
		g.set_physics_process(false)
		_events()
		print("EVENT CHECK failures=",failures)
		get_tree().quit(failures)
		return
	if mode=="line_flight":
		g.set_physics_process(false)
		_flight()
		print("FLIGHT CHECK failures=",failures)
		get_tree().quit(failures)
		return
	if mode=="line_pedals":
		g.set_physics_process(false)
		_curves()
		_pedals()
		print("CHECK pedals failures=",failures)
		get_tree().quit(failures)
		return
	if mode in ["line_map","line_keys","line_album"]:
		g.set_physics_process(false)
		if mode=="line_map": _map()
		elif mode=="line_album": _album()
		else: _keys_test()
		print("LINE CHECK failures=",failures)
		get_tree().quit(failures)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--take="):
			chapter=clampi(int(arg.trim_prefix("--take="))-1,0,4)
			end_chapter=chapter
	if mode in ["line_invert","line_invert_left","line_roll","line_roll_left","line_river"]:
		if mode!="line_river": sky_sign=-1. if mode.ends_with("_left") else 1.
		chapter=3
		end_chapter=3
	if mode=="line_currents":
		road_reel=true
		mode=CLIPS[0]
		end_chapter=0
	process_physics_priority=-20
	g.arcade.event.connect(_log)
	_start()
	set_physics_process(true)

func _start() -> void:
	var fast:=mode.begins_with("line_roll")
	var start:=0.
	if mode=="line_river" or fast: start=g.Book.RIVER_PREVIEW
	elif sky_sign!=0.: start=g.Book.SKYWAY_PREVIEW
	if mode=="line_show": start=REEL_STARTS[chapter]
	if mode=="line_tide": start=g.Book.CURRENT_PREVIEW
	if mode=="line_delivery": start=5520.
	if mode=="line_rain": start=30000.
	if mode=="line_fork_right": start=5200.
	# The parked games belong to the free run.
	if mode=="line_stunts": g.start_run()
	else: g.begin_story(chapter,false,start)
	if mode=="line_fork_right": g.arcade.shields=1
	assert(not g.demo and not g.story.auto)
	tick=0
	flying=false
	takeoffs=0
	rails=0
	releases=0
	last_landing=-200
	prev_lock=0.
	landed_hits=0
	original_music=true
	keys.clear()
	replay_gas=false
	var sequence:String="W0-18300"+RIVER_ENTRY+" A876-890" if mode=="line_river" else TAKES[chapter]
	if mode=="line_tide":
		sequence="W0-3000 A126-130 A131-132 D132-151 D153-154 A179-180 D217-218 D224-225 A225-248"
	elif mode=="line_pack":
		sequence="W0-3000 D102-113 A227-245 D375-388"
	elif mode=="line_delivery":
		sequence="W0-1200 A144-163 A165-166 D274-275 D278-279 A279-297 A303-304 A316-317 D317-335 D368-369 N399"
	elif mode=="line_rain":
		sequence="W0-1300 D92-100 A192-205 A284-300 D317-362 A483-495 D521-535"
	if fast:
		sequence="W0-963 S963-1042"+RIVER_ENTRY+(" D858-897 W1444-18300" if sky_sign>0. else " A838-954 W1338-18300")
	elif sky_sign!=0.:
		sequence="W0-18300 D138-198 A550-571 D601-622 N677" if sky_sign>0. else "W0-18300 A58-171 D650-671 A694-714 N754"
	if mode=="line_show": sequence=REEL_INPUTS[chapter]
	if mode=="line_fork_right": sequence="W0-2400"
	if mode=="line_upper_bet": sequence="W0-6000"
	if mode=="line_stunts":
		g._launch()
		sequence="D675-710 N1190-1998 N2055-2062 N2640-2840 N3360-3840 W3834-4250"
		for at in [80,3360]:
			for i in (17 if at==80 else 29):
				var on:int=at+14*i
				sequence+=" %s%d-%d"%["A" if i%2==0 else "D",on,on+12]
	if mode=="line_hover":
		g._launch()
		sequence="A39-96 D123-188 N225 N267-366 A310-356 D375-415 A426-455 D470-512 N482 N530 A606-632 D651-690 N697-750 A727-782 D807-846 N815"
	for spec in sequence.split(" ",false):
		var span=spec.substr(1).split("-")
		var first:=int(span[0])
		var last:=int(span[1]) if span.size()>1 else first+3
		for k in [first,last]:
			if not keys.has(k): keys[k]=[]
			keys[k].append(BUTTONS[spec[0]]*(1 if k==first else -1))

func _log(kind:StringName,id:StringName,s:float,x:float,_value:float) -> void:
	if kind==&"scrape" and id==&"rail" and tick-last_landing<=75: landed_hits+=1
	if kind==&"reward" and id==&"cell" and g.events.following:
		print("STRIP CELL s=",roundi(s)," x=",snappedf(x,.01)," lane=",g.events.tide_lane," tick=",tick)
	if kind in [&"damage",&"scrape"] or (kind==&"reward" and id in [&"kill",&"gate",&"armed",&"slam",&"cargo",&"tide"]):
		print("EVENT ",chapter+1," ",tick," ",kind," ",id," s=",roundi(s)," x=",snappedf(x,.01)," afterLand=",tick-last_landing)

func _check(ok:bool,label:String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1

func _key(code:int,down:bool) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.pressed=down
	e.set_meta("replay",true)
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _strip_traffic() -> void:
	const DT:=1./60.
	var d=g.traffic
	var p=g.pilot
	var e=g.events
	# Place one car on the entry line. Patrols and trucks move with the
	# encounter anchor, so use their actual bumper approach, not the anchor.
	for kind in [&"racer",&"patrol",&"hauler"]:
		for gap in [9.,32.,90.]:
			for fast in [false,true]:
				g.begin_story(0,false,g.Book.FIRST_CURRENT+108.,431)
				for car in d.rivals: d._retire(car)
				g.speed=g.Arcade.FLOW_SPEED if fast else g.Arcade.GATE_SPEED
				if fast: g.arcade.flow_left=8.
				p.lateral=e.streams((g.distance-e.active.start)/e.active.length).x+.3
				d.prev_x=p.lateral
				var front=d.rivals[2] if kind==&"racer" else d._free()
				d._place(front,kind,g.distance+gap,p.lateral,false,21)
				front.anchor=g.distance+gap/(1.-front.ratio)
				front.pace=90.
				front.recharge=10. # Keep this a slower car for the full approach.
				front.lead=340.
				front.live=true
				_key(KEY_W,true)
				var crossed:=false
				var overlap:=false
				var slowed:=false
				var on_line:=true
				for i in 245:
					g._drive(DT)
					on_line=on_line and e.following
					slowed=slowed or g.speed<155.
					if absf(front.s-g.distance)<d.BODY_S+front.depth:
						overlap=overlap or absf(front.x-p.lateral)<d.BODY_X+front.half
					if g.distance-front.s>7.:
						crossed=true
						break
				_key(KEY_W,false)
				print("YIELD ",kind," gap=",gap," fast=",fast," remaining=",snappedf(front.s-g.distance,.01)," overlap=",overlap," on_line=",on_line," slowed=",slowed," hp=",g.arcade.shields)
				_check(crossed and on_line and not overlap and not slowed and g.arcade.shields==3 and g.arcade.hits==0 and g.arcade.takedowns==0,"guided pass %s at %d m / %s"%[kind,gap,"flow" if fast else "normal"])
	# Both vehicles occupy the same stretch. The closer car should take
	# the vacant side. The same nose impact under steering must still count.
	g.begin_story(0,false,g.Book.FIRST_CURRENT+108.,431)
	for car in d.rivals: d._retire(car)
	p.lateral=e.streams((g.distance-e.active.start)/e.active.length).x
	d.prev_x=p.lateral
	g.speed=g.Arcade.GATE_SPEED
	var pair:=[]
	for side in [0.,1.]:
		var truck=d._free()
		d._place(truck,&"hauler",g.distance+44.,p.lateral+4.*side,false,21)
		truck.live=true
		truck.lead=340.
		truck.s=truck.anchor-truck.ratio*44.
		pair.append(truck)
	_key(KEY_W,true)
	var separated:=true
	for i in 23:
		g._drive(DT)
		if absf(pair[0].s-g.distance)<6.:
			separated=separated and pair[0].x<p.lateral-3. and pair[1].x>p.lateral+3.
	_key(KEY_W,false)
	_check(separated and g.arcade.hits==0 and g.distance>pair[0].s+6.,"two trucks leave a physical gap")
	g.begin_story(0,false,g.Book.FIRST_CURRENT+108.,431)
	for car in d.rivals: d._retire(car)
	p.lateral=e.streams((g.distance-e.active.start)/e.active.length).x
	d.prev_x=p.lateral
	g.speed=g.Arcade.GATE_SPEED
	var manual=d._free()
	d._place(manual,&"hauler",g.distance+11.,p.lateral,false,21)
	manual.lead=340.
	_key(KEY_W,true)
	_key(KEY_A,true)
	for i in 6: g._drive(DT)
	_key(KEY_A,false)
	_key(KEY_W,false)
	_check(not e.following and g.arcade.hits==1 and g.arcade.shields==2,"manual steering preserves normal vehicle contact")
	g.home()

func _bands() -> void:
	const DT:=1./60.
	var e=g.events
	var p=g.pilot
	# Start a few metres before the same moving split seen in the key reel.
	# Replay both branches with a normal entry, a coasting nitro exit,
	# then an overlapping nitro or FLOW that expires inside the strip.
	for lane in 2:
		for entry in [&"normal",&"coast",&"nitro",&"flow"]:
			g.begin_story(0,false,g.Book.FIRST_CURRENT+16.,431)
			var tide=e.active
			p.lateral=e.streams(0.).x+(-.8 if lane==0 else .8)
			g.speed=g.BASE_SPEED
			if entry in [&"coast",&"nitro"]: g.speed=724./3.6
			if entry==&"coast": g.arcade.extend_burst(&"gate",1.55)
			if entry==&"nitro":
				g.arcade.energy=100.
				g.arcade.tap_nitro()
			if entry==&"flow":
				g.arcade.flow_left=.55
				g.speed=g.Arcade.FLOW_SPEED
			var target:float=g.Arcade.STRIP_BOOST_SPEED if entry in [&"nitro",&"flow"] else g.Arcade.STRIP_SPEED
			var no_loss:=true
			var peak_fov:=0.
			var max_step:=0.
			_key(KEY_W,true)
			var steps:=0
			var followed:=0
			var bends:=0
			var peak_error:=0.
			var clear:=true
			for i in 420:
				# Hitstop has no motion or steering tick.
				var old:float=g.distance
				var prior:float=g.speed
				var last_fov:float=g.camera.fov
				g._drive(DT)
				peak_fov=maxf(peak_fov,g.camera.fov)
				max_step=maxf(max_step,absf(last_fov-g.camera.fov))
				if old<tide.start and g.distance>=tide.start:
					_check(e.following and g.arcade.hits==0,"protect the exact entry tick")
				if old>=tide.start and old<tide.end() and g.distance>old:
					if g.speed<prior-.001: no_loss=false
					steps+=1
					if e.following and e.tide_lane==lane: followed+=1
					if g.distance<tide.end():
						for item in g.traffic.items:
							if item.active and item.s>=tide.start and item.s<=tide.end(): clear=false
						for car in g.traffic.actors:
							if car.active and car.grid<0 and car.s>=tide.start and car.s<=tide.end(): clear=false
						peak_error=maxf(peak_error,absf(p.lateral-e.lanes[lane]))
						if absf(g.road.course.curvature(g.distance))>.25*g.Track.MAX_CURVATURE and g.speed>150. and g.arcade.gate_time>0.: bends+=1
				if g.distance>=tide.end(): break
			print("STRIP lane=",lane," entry=",entry," exit_kmh=",roundi(g.speed*3.6)," guided=",followed,"/",steps," turns=",bends," max_error=",peak_error," fov=",peak_fov," step=",max_step)
			_check(peak_fov>=108. and max_step<2.,"camera opens smoothly at strip speed")
			_check(no_loss and g.arcade.hits==0 and g.speed>=target-.001 and g.arcade.nitro_left==0. and g.arcade.flow_left==0.,"strip holds peak speed after other boosts expire")
			_check(clear and g.arcade.cells==0,"both branches stay free of pickups and scripted traffic, including preview rows")
			_check(steps>=floori(tide.length/g.Arcade.STRIP_BOOST_SPEED/DT)-1 and followed==steps and peak_error<1. and bends>20 and g.distance>=tide.end(),"W keeps one moving branch through the bend and merge")
			g._drive(DT)
			_check(not e.following and e.tide_lane==-1,"release at the end while W stays down")
			_key(KEY_W,false)
	g.begin_story(0,false,g.Book.FIRST_CURRENT+330.,431)
	var u:float=(g.distance-e.active.start)/e.active.length
	var pair:Vector2=e.streams(u)
	g.speed=g.BASE_SPEED
	p.lateral=(pair.x+pair.y)*.5
	_key(KEY_W,true)
	g._drive(DT)
	_check(not e.following,"no pull across the gap")
	p.lateral=e.lanes.y+e.RADIUS-.03
	p.velocity=p.MAX_LATERAL
	for i in 14: g._drive(DT)
	_check(e.following and e.tide_lane==1 and absf(p.lateral-e.lanes.y)<.4,"catch the outer edge against residual steering")
	_key(KEY_A,true)
	g._drive(DT)
	_check(not e.following and e.tide_lane==-1,"steering overrides on the same tick")
	_key(KEY_A,false)
	g._drive(DT)
	_check(e.following,"releasing steering inside the stripe reconnects")
	_key(KEY_S,true)
	var before:float=g.speed
	g._drive(DT)
	_check(not e.following and g.speed<before,"braking interrupts guidance and thrust")
	_key(KEY_S,false)
	_key(KEY_W,false)
	g._drive(DT)
	_check(not e.following,"coasting is free")
	var pad:float=30000.+g.Book.PAD_STARTS[0]
	g.begin_story(3,false,pad-6.,431)
	var clear_pad:=true
	for item in g.traffic.items:
		if item.active and item.s>=pad and item.s<=pad+g.Book.PAD_LENGTH: clear_pad=false
	_check(clear_pad,"green pad contains no preview cells or other pickups")
	p.lateral=3.05
	g.speed=g.BASE_SPEED
	_key(KEY_W,true)
	for i in 24: g._drive(DT)
	print("PAD s=",g.distance," x=",p.lateral," contact=",p.contact_age," hit=",g.arcade.hits," air=",p.air," speed=",g.speed," guide=",e.following)
	_check(e.following and absf(p.lateral-4.2)<.18 and g.speed>145.,"green pad centres and accelerates")
	for i in 25: g._drive(DT)
	_check(not e.following and g.arcade.strip_time>0. and g.speed>g.Arcade.MAX_SPEED,"pad thrust continues beyond the arrow")
	_check(g.arcade.cells==0,"no pickups while following the pad")
	_key(KEY_W,false)
	g.begin_story(1,false,15000.,431)
	var stripe:float=e.active.side*g.Track.WING
	_check(e.overlaps_strip(15100.,15100.),"fast bridge reserved across all lanes")
	p.lateral=stripe+1.5
	g.speed=g.BASE_SPEED
	_key(KEY_W,true)
	for i in 25: g._drive(DT)
	_check(e.following and absf(p.lateral-stripe)<.15 and g.speed>g.Arcade.GATE_SPEED,"fast bridge accelerates from entry")
	for i in 42: g._drive(DT)
	_check(g.speed>=g.Arcade.STRIP_SPEED,"bridge reaches strip speed")
	_key(KEY_W,false)
	g.home()
	_check(not e.following and e.tide_lane==-1,"menu clears the guide")

func _flight() -> void:
	const DT:=1./60.
	var timings:=[]
	for route in 4:
		g.begin_express(1)
		g._launch()
		_key(KEY_W,true)
		var tapped:=false
		var high:=0.
		var on_strip:=0
		var deck_clear:=true
		var deck_peak:=0.
		var ticks:=0
		var steer:=KEY_A if route==0 else KEY_D
		while g.distance<1080. and ticks<850:
			if ticks==94: _key(steer,true)
			if ticks==117: _key(steer,false)
			if route==1 and ticks in [276,315]: _key(KEY_A,ticks==276)
			if route>=2 and not tapped and g.distance>=298.:
				_key(KEY_SPACE,true)
				_key(KEY_SPACE,false)
				tapped=true
			if route==3 and g.distance>630. and g.distance<775.: _key(KEY_A,true)
			elif route==3 and Input.is_action_pressed("left_bank"): _key(KEY_A,false)
			g._physics_process(DT)
			high=maxf(high,g.pilot.air)
			if g.events.following:
				on_strip+=1
				deck_peak=maxf(deck_peak,g.speed)
				deck_clear=deck_clear and g.flight.shown==0
			ticks+=1
		_key(KEY_W,false)
		_key(KEY_A,false)
		timings.append(ticks)
		print("ROUTE ",route," ticks=",ticks," altitude=",high," cells=",g.flight.collected," lanes=",g.flight.fast_lanes," hits=",g.arcade.hits)
		_check(g.distance>=1080. and not g.demo and g.pilot.air==0. and not g.flight.express,"manual route returns to ground "+str(route))
		if route<2: _check(on_strip==0,"no steering assist below the elevated deck")
		elif route==2: _check(on_strip>70 and deck_clear and deck_peak>=g.Arcade.STRIP_SPEED and g.flight.collected==17,"W holds the clear deck and receives the full distance bonus after four jump gems")
		else: _check(on_strip>0,"steering can override an active deck guide")
		match route:
			0: _check(high==0. and g.arcade.hits==0 and g.flight.collected==0,"safe lane bypasses ramp and convoy")
			1: _check(high>4. and high<7. and g.flight.collected>=2 and g.flight.landings==1 and g.arcade.hits==0,"unboosted ramp clears convoy with air steering")
			2: _check(high>8. and g.flight.fast_lanes==1 and g.flight.collected>=12 and g.flight.landings==1 and g.arcade.hits==0 and timings[2]<timings[0],"tap reaches the elevated shortcut and saves time")
			3: _check(g.flight.fast_lanes==1 and g.flight.collected<14 and g.pilot.lateral<0.,"steering off deck releases support")
	for approach in 2:
		g.begin_story(1,false,14210.,431)
		g.speed=118.
		g.arcade.energy=80.
		_key(KEY_W,true)
		if approach==1:
			_key(KEY_SPACE,true)
			_key(KEY_SPACE,false)
		var top:=0.
		var touchdown:=0.
		for i in 240:
			g.pilot.lateral=3.85
			g.pilot.velocity=0.
			g._drive(DT)
			top=maxf(top,g.pilot.air)
			if g.pilot.touchdown:
				touchdown=g.distance
				break
		_key(KEY_W,false)
		_check(g.flight.landings==1 and g.flight.collected>=3 and g.arcade.gate_time>0. and g.arcade.hits==0,"bridge pickup and landing "+str(approach))
		_check((top>5. and touchdown>14530.) if approach else (top<4.5 and touchdown<14510.),"speed locks launch arc "+str(approach))
	g.begin_story(1,false,11850.,431)
	for bar in g.road.HURDLES:
		g.pilot.lateral=g.road.energy_line(bar)
		g.road.upper_contacts(bar-1.,bar+1.,g.pilot,g.arcade)
		_check(g._lift_at(g.road.HIGH+bar)==0. and g.tower.hurdles==0 and g.arcade.burst_source==&"slalom","clean slalom "+str(bar))
	g.pilot.lateral=6.
	g.road.upper_contacts(208.,211.,g.pilot,g.arcade)
	_check(g.tower.hurdles==1 and g.arcade.rub_loss>0. and g.arcade.hits==0,"clipping a slalom panel loses the wager without costing a shield")
	for correct in [true,false]:
		g.begin_express(2)
		var portal=g.traffic.nearest(0.)
		_check(portal!=null and portal.portal and portal.x<0.,"gate scheduled on the indicated side")
		if not portal: continue
		var line:float=portal.x if correct else -portal.x
		g.traffic.prev_s=portal.s-1.
		g.traffic.prev_x=line
		g.traffic._resolve(portal,portal.s+1.,line,false)
		_check(g.arcade.hits==(0 if correct else 1) and (g.arcade.gate_time>0.)==correct,"ground gate choice "+str(correct))
	g.begin_story(0,false,g.Book.FINISH-50.,431)
	_key(KEY_W,true)
	for i in 360:
		g._physics_process(DT)
		if g.phase==g.Phase.STANDINGS: g.continue_stage()
		if g.story.link: break
	_check(g.story.link and g.story.chapter==0 and g.phase==g.Phase.GRID and g.speed==0. and g.story.rows.size()==1,"held W waits on the next grid")
	for i in 253: g._physics_process(DT)
	_check(g.phase==g.Phase.RUNNING and g.speed>0. and g.distance>0.,"held W starts the link on green")
	var before:int=g.story.total
	g.arcade.shields=0
	g.arcade.damage(&"wall",g.distance,0.,0.)
	g._drive(DT)
	_key(KEY_W,false)
	g.start_run()
	_check(g.story.link and g.distance==0. and g.story.total==before and g.arcade.shields==3 and g.story.rows.size()==1,"link retry preserves city score")
	g.home()
	_check(not g.story.link and g.traffic.express<0 and not g.flight.deck.visible,"menu clears link and deck")

func _curves() -> void:
	const DT:=1./60.
	g.begin_story(0,false,14500.,431)
	var p=g.pilot
	var angles:Array[float]=[]
	for pair in [Vector2(.25,118.),Vector2(.75,118.),Vector2(1.55,118.),Vector2(.75,60.),Vector2(.75,212.)]:
		p.reset()
		for i in 45:
			p._drift_response(DT,1.,pair.x,pair.y,true,null,0.)
		angles.append(p.drift_turn)
	_check(angles[0]>.1 and angles[0]<angles[1] and angles[1]<angles[2] and angles[2]<1.,"sweep, corner and hairpin retain distinct angles")
	_check(angles[3]<angles[1] and angles[1]<angles[4],"same bend responds to speed")
	# At the station chicane exit there is still a bend under the hull, but
	# the line ahead is straightening. Compare at identical speed and angle.
	var exit_s:=15462.
	var turn:float=g.road.course.turn_at(exit_s,0.)/g.Track.MAX_CURVATURE
	var local:=0.
	for preview in [false,true]:
		p.reset()
		for i in 42:
			p._drift_response(DT,-1.,turn,122.,true,g.road.course if preview else null,exit_s)
		if not preview: local=p.drift_turn
	_check(local+.06<p.drift_turn and p.drift_turn<0.,"unwind before the road straightens without steering into the next bend")
	# Isolate the road input from steering, bank and thrust.
	var arcs:Array[float]=[]
	for bend in [0.,.25,.5,1.,1.5,.5]:
		p.reset()
		p.drift_grip=1.
		var boost:=arcs.size()==5
		p.velocity=-9. if boost else 6.
		for i in 42: p.animate(i*DT,DT,1.,1.,bend,1. if boost else 0.)
		var jet:Vector3=p.jet.get_shader_parameter("drift")
		arcs.append(Vector2(jet.y,jet.z).length())
	_check(arcs[0]==0. and arcs[1]>0. and arcs[1]<arcs[2] and arcs[2]<arcs[3] and arcs[3]<arcs[4] and arcs[4]<.73,"jet curvature follows the lane with bounded hairpins")
	_check(is_equal_approx(arcs[2],arcs[5]),"steering and boost do not exaggerate the same bend")
	p.reset()
	var largest:=0.
	var crossings:=0
	var jet_crossings:=0
	var prev_arc:=0.
	for i in 90:
		var side:=1. if i<45 else -1.
		var prev:float=p.drift_turn
		var bend:=side*.82
		var held:bool=p.auto_drift(side,bend,132.,false)
		p.maneuver(DT,side,bend,132.,held,false,false,g.arcade,0.)
		p.animate(i*DT,DT,1.,1.,bend,p.launch_burst())
		var wake:Vector3=p.jet.get_shader_parameter("drift")
		if prev_arc>0. and wake.y<=0.: jet_crossings+=1
		prev_arc=wake.y
		if i in [44,89]:
			_check(side*wake.y>.5 and absf((p.shell.basis*Vector3(wake.y,wake.z,0.)).y)<.02,"jet arcs back along the banked road")
			_check(wake==p.heat.get_shader_parameter("drift") and wake==p.ions.get_shader_parameter("drift"),"heat and spray follow the same arc")
		if i==0: _check(p.drift_turn>0. and p.drift_turn<.05 and p.drift_grip<.25,"no snap on entry")
		if i==45: _check(p.release==2 and p.launch_burst()==0. and p.drift_turn>.5,"exit pays once before the boost effect ramps up")
		if i==51: _check(p.release==0 and p.launch_burst()>.6,"exit thrust builds during reversal")
		if prev>0. and p.drift_turn<=0.: crossings+=1
		largest=maxf(largest,absf(p.drift_turn-prev))
	_check(crossings==1 and p.drift_turn<-.6 and largest<.17,"S bend crosses neutral once with continuous motion")
	_check(jet_crossings==1,"jet reverses once through an S bend")
	var brake:bool=p.auto_drift(-1.,-.82,132.,true)
	p.maneuver(DT,-1.,-.82,132.,brake,false,false,g.arcade,0.)
	_check(not brake and p.bank_level==0 and p.release==0 and p.drift_turn<-.5 and p.drift_grip<-.5,"brake cancels charge but preserves momentum")
	for i in 55: p.maneuver(DT,0.,0.,132.,false,false,false,g.arcade,0.)
	_check(p.drift_turn==0. and p.drift_grip==0. and p.drift_rate==0.,"release settles fully")
	p.maneuver(DT,1.,.7,132.,true,false,false,g.arcade,0.)
	p.reset()
	_check(p.drift_turn==0. and p.drift_grip==0. and p.drift_rate==0.,"retry clears slip and angular velocity")
	_check(p.jet.get_shader_parameter("drift")==Vector3.ZERO,"retry clears jet curvature")

func _parked_controls() -> void:
	const DT:=1./60.
	g.begin_story(0,false)
	var p=g.pilot
	_key(KEY_LEFT,true)
	for i in 18: g._physics_process(DT)
	_check(p.shell.rotation.z>.14 and g.speed==0.,"countdown left key tilts the shell")
	_key(KEY_LEFT,false)
	g._launch()
	for i in 36: g._drive(DT)
	_key(KEY_RIGHT,true)
	_key(KEY_RIGHT,false)
	_key(KEY_SPACE,true)
	_key(KEY_SPACE,false)
	for i in 5: g._drive(DT)
	_check(p.shell.rotation.z<-.06 and p.idle_rev>.8 and Audio.idle_load>.8,"between-tick steering and empty-tank nitro taps")
	for i in 45: g._drive(DT)
	_check(absf(p.shell.rotation.z)<.01 and p.idle_rev==0. and Audio.idle_load==0.,"short controls release cleanly")
	_key(KEY_W,true)
	for i in 28: g._drive(DT)
	_key(KEY_W,false)
	_key(KEY_S,true)
	for i in 60: g._drive(DT)
	var where:float=g.distance
	var lane:float=p.lateral
	g.arcade.energy=68.
	_key(KEY_D,true)
	_key(KEY_SPACE,true)
	for i in 65: g._drive(DT)
	_check(g.departed and g.speed==0. and g.distance==where and p.lateral==lane and p.shell.rotation.z<-.14 and p.idle_rev>.4,"bank and rev at a mid-race stop without moving")
	_check(g.arcade.energy==68. and g.arcade.nitro_left==0. and g.arcade.mode==&"" and g.arcade.boost_seconds==0.,"parked rev neither spends nor queues a segment")
	_key(KEY_A,true)
	for i in 30: g._drive(DT)
	_check(absf(p.shell.rotation.z)<.02,"opposing directions cancel")
	_key(KEY_A,false)
	_key(KEY_D,false)
	_key(KEY_S,false)
	_key(KEY_W,true)
	for i in 21: g._drive(DT)
	_check(g.speed>0. and p.idle_rev==0. and g.arcade.energy==68. and g.arcade.mode==&"","holding a parked rev through launch does not fire nitro")
	_key(KEY_SPACE,false)
	_key(KEY_W,false)
	g.begin_story(4,false)
	g._launch()
	var press:=InputEventJoypadButton.new()
	press.button_index=JOY_BUTTON_X
	press.pressed=true
	press.set_meta("replay",true)
	Input.parse_input_event(press)
	Input.flush_buffered_events()
	Input.action_press("left_bank",.5)
	for i in 23: g._drive(DT)
	_check(p.idle_bank==-.5 and p.idle_rev>.4 and g.elapsed==0. and not g.departed,"stick strength and X work before solo boss launch")
	Input.action_release("left_bank")
	press=press.duplicate()
	press.pressed=false
	Input.parse_input_event(press)
	Input.flush_buffered_events()
	g.pause_run()
	g.resume_run()
	_check(p.idle_bank==0. and p.idle_rev==0. and Audio.idle_load==0.,"no latched idle controls across pause")
	g.begin_story(0,true)
	g._launch()
	_key(KEY_D,true)
	_key(KEY_SPACE,true)
	for i in 6: g._drive(DT)
	_check(p.idle_bank==0. and p.idle_rev==0.,"no manual rev on autopilot")
	_key(KEY_SPACE,false)
	_key(KEY_D,false)

func _pedals() -> void:
	_parked_controls()
	const DT:=1./60.
	for city in 5:
		g.begin_story(city,false)
		var origin:float=g.distance
		g._launch()
		for i in 102: g._drive(DT)
		g._update_display()
		_check(not g.demo and g.speed==0. and g.distance==origin and g.arcade.hits==0 and g.halo.live and g.halo.chapter==city,"city %d player waits for W with live music"%(city+1))
		_check(g.elapsed==0. if city==4 else g.elapsed>1.6 and g.traffic.rank==6,"race clock runs without W except in solo boss intro")
	g.begin_story(0,false)
	g._launch()
	g.arcade.energy=51.
	_key(KEY_SPACE,true)
	_key(KEY_SPACE,false)
	for i in 10: g._drive(DT)
	_check(g.speed==0. and g.arcade.energy==51. and not InputMap.has_action("jump"),"nitro cannot launch from rest, no jump binding")
	_key(KEY_W,true)
	_key(KEY_SHIFT,true)
	for i in 70: g._drive(DT)
	_check(not InputMap.has_action("drift") and g.arcade.mode!=&"manual" and g.pilot.bank_time==0.,"Shift has no driving action")
	_key(KEY_SHIFT,false)
	_check(g.speed>90. and g.pilot.air==0. and g.pilot.rise==0.,"W applies throttle without takeoff")
	var p=g.pilot
	_check(not p.auto_drift(1.,0.,130.,false) and not p.auto_drift(1.,.7,27.,false) and not p.auto_drift(-1.,.7,130.,false),"no drift on straights, at low speed or steering away")
	for i in 240:
		if g.distance>=g.Book.START+408.: break
		g._drive(DT)
	_key(KEY_A,true)
	for i in 20: g._drive(DT)
	_key(KEY_A,false)
	_check(p.bank_level>0 and p.drift_turn<-.2 and p.dash<=0.,"steer into the first left bend to drift")
	var launches:=0
	for i in 65:
		var old:float=g.speed
		g._drive(DT)
		if p.release>0 and g.speed>old: launches+=1
	_check(launches==1 and p.bank_level==0,"straightening the stick keeps one charged launch at corner exit")
	g.arcade.energy=100.
	_key(KEY_D,true)
	for i in 4: g._drive(DT)
	_key(KEY_D,false)
	_key(KEY_D,true)
	g._drive(DT)
	_key(KEY_D,false)
	_check(p.dash>0. and p.velocity>25. and p.bank_time==0.,"double-tap still side-shifts")
	g.begin_story(4,false)
	g._launch()
	_key(KEY_W,true)
	g.speed=g.BASE_SPEED
	g.arcade.energy=100.
	g.arcade.stop=.04
	_key(KEY_SPACE,true)
	_key(KEY_SPACE,false)
	for i in 4: g._drive(DT)
	_check(g.arcade.mode==&"manual" and not Input.is_action_pressed("thrust"),"tap survives hitstop and key-up")
	for i in 53: g._drive(DT)
	_check(g.speed*3.6>=750. and p.supersonic,"one tap reaches sonic speed")
	_key(KEY_SPACE,true)
	for i in 100: g._drive(DT)
	_check(g.arcade.mode==&"" and is_equal_approx(g.arcade.energy,200./3.),"no stack or auto-repeat while held")
	_key(KEY_SPACE,false)
	_key(KEY_SPACE,true)
	for i in 100: g._drive(DT)
	_check(is_equal_approx(g.arcade.energy,100./3.) and g.arcade.mode==&"","holding a fresh press consumes just one more segment")
	_key(KEY_SPACE,false)
	_key(KEY_SPACE,true)
	_key(KEY_SPACE,false)
	for i in 70: g._drive(DT)
	_check(g.arcade.energy==0. and g.arcade.mode==&"","three taps empty a full tank")
	_key(KEY_SPACE,true)
	g.arcade.energy=12.
	g._drive(DT)
	_check(g.arcade.mode==&"" and g.arcade.energy==12.,"empty tap cannot spend later pickups")
	_key(KEY_SPACE,false)
	_key(KEY_SPACE,true)
	_key(KEY_SPACE,false)
	g._drive(DT)
	_check(g.arcade.mode==&"manual","partial segment fires")
	for i in 26: g._drive(DT)
	_check(g.arcade.energy==0. and g.arcade.mode==&"","partial segment ends at zero")
	g.arcade.energy=100.
	_key(KEY_SPACE,true)
	g._drive(DT)
	_key(KEY_W,false)
	g.arcade.flow_left=3.
	g.arcade.gate_time=2.
	g.traffic.drafting=true
	var energy:float=g.arcade.energy
	var coasts:=true
	for i in 40:
		var before:float=g.speed
		g._pedals()
		g._engine(DT)
		coasts=coasts and g.speed<before
	_check(coasts and g.speed>100. and g.arcade.energy==energy and g.arcade.nitro_left==0.,"W release cuts nitro even in draft/flow/gate")
	_key(KEY_W,true)
	_key(KEY_SPACE,false)
	_key(KEY_SPACE,true)
	_key(KEY_S,true)
	for i in 130:
		g._pedals()
		g._engine(DT)
	_check(g.speed==0. and g.braking and not g.throttle and g.arcade.nitro_left==0.,"S overrides W and cancels nitro")
	for code in [KEY_W,KEY_S,KEY_SPACE]: _key(code,false)
	g.begin_story(1,false,14350.)
	g.speed=g.BASE_SPEED
	g.pilot.lateral=-3.85
	_key(KEY_W,true)
	for i in 32:
		g._drive(DT)
		if g.phase==g.Phase.CRASH: break
	_check(g.missed_lane>0. and g.phase==g.Phase.CRASH,"wrong lane falls despite full speed")
	g.begin_story(1,false,14350.)
	g.speed=g.BASE_SPEED
	g.pilot.lateral=3.85
	_key(KEY_W,true)
	for i in 32:
		g._drive(DT)
		if g.distance>=14383.: break
	_key(KEY_S,true)
	for i in 22:g._drive(DT)
	_check(g.distance>14417. and g.speed>0. and not g.missed_jump,"braking after launch still clears the gap")
	_key(KEY_S,false)
	_key(KEY_W,false)
	g.pause_run()
	g.resume_run()
	_check(not Input.is_action_pressed("gas") and not Input.is_action_pressed("thrust"),"pause clears pedal inputs")
	g.begin_story(0,false)
	g._launch()
	_key(KEY_A,true)
	for i in 35: g._drive(DT)
	_key(KEY_A,false)
	_check(g.pilot.lateral==0. and g.distance==g.Book.START,"steering alone cannot drive off")

func _song(id:StringName,city:int) -> void:
	var deck:AudioStreamPlayer=Audio.decks[Audio.current]
	g.halo.listen(city)
	var valid:bool=deck.playing and deck.stream==Audio.sounds[id] and deck.pitch_scale==1. and deck.stream.loop
	_check(valid and g.halo.live and g.halo.active_song==id and g.halo.chapter==city and absf(deck.stream.get_length()-g.halo.height/40.)<.03,"master + light map "+id)

func _album() -> void:
	_check(Audio.misses==0 and g.halo.maps.size()==Audio.MUSIC.size(),"all album resources in build")
	_song(&"menu",0)
	g.start_run()
	g._launch()
	_song(&"coast",0)
	g.pause_run()
	g.resume_run()
	_song(&"coast",0)
	for city in 4:
		g.begin_story(city,false,city*g.Book.LENGTH+g.Book.FINISH)
		_song(g.Book.MUSIC[city],city)
		var pedal:=KEY_W if city%2==1 else KEY_S
		_key(pedal,true)
		g._finish_chapter()
		g._cross(g.Book.CROSS_SECONDS)
		_check(g.phase==g.Phase.STANDINGS,"city score before music handoff")
		g.continue_stage()
		g._cross(1.)
		_song(g.Book.LINK_MUSIC[city],city)
		var deck:AudioStreamPlayer=Audio.decks[Audio.current]
		var playback:=deck.get_stream_playback()
		for i in 253: g._physics_process(1./60.)
		_check(deck==Audio.decks[Audio.current] and playback==deck.get_stream_playback(),"no repeat at handoff "+str(city+1))
		_check(g.throttle==(pedal==KEY_W) and g.braking==(pedal==KEY_S) and (g.speed>0.)==g.throttle,"held pedal through chapter "+str(city+1))
		_check(g.story.link and g.traffic.express==city,"express course at handoff "+str(city+1))
		_key(pedal,false)
		g.distance=g.Book.FINISH
		g.road.reset(g.Book.SEEDS[city]+31891,g.distance)
		g._finish_chapter()
		g._cross(g.Book.CROSS_SECONDS)
		_check(g.phase==g.Phase.STANDINGS,"express score before music handoff")
		g.continue_stage()
		g._cross(1.)
		_check(g.events.chapter==city+1,"road cues at handoff "+str(city+1))
		_song(g.Book.MUSIC[city+1],city+1)
	Audio.begin_finale()
	g.eclipse.death=g.eclipse.DAWN-.005
	g.eclipse.credits(.01)
	_song(&"ending",4)
	if DisplayServer.get_name()=="headless":
		var length:float=Audio.sounds[&"violet"].get_length()
		_check(absf(Audio.pulse(14.37)-32.)<.05 and absf(Audio.pulse(length+85.18)-192.)<.05,"Violet Relay downbeats and loop")

func _keys_test() -> void:
	# Drive across every line, including the two outer branches. The playing
	# master and its playback instance must survive every steering change.
	for c in g.Book.COUNT:
		g.begin_story(c,false)
		if g.phase==g.Phase.COUNTDOWN: g._launch()
		_key(KEY_W,true)
		var deck:AudioStreamPlayer=Audio.decks[Audio.current]
		var original:AudioStream=Audio.sounds[g.Book.MUSIC[c]]
		var playback:=deck.get_stream_playback()
		for i in [2,0,1,3,4,2]:
			g.pilot.lateral=g.Track.lane_x(i)
			g.pilot.velocity=0.
			for j in 24: g._drive(1./60.)
			_check(deck.bus==&"Music" and deck.stream==original and deck.pitch_scale==1. and deck.get_stream_playback()==playback,"chapter %d position %d keeps original music"%[c+1,i])
		_key(KEY_W,false)
		g.pause_run()
		_check(Audio.decks[Audio.current].stream==Audio.sounds[&"menu"],"pause music "+str(c))
		g.resume_run()
		_check(Audio.decks[Audio.current].stream==original,"resume original "+str(c))
	for branch in [-1,1]:
		g.begin_story(0,false,g.Book.COURT_PREVIEW)
		_key(KEY_W,true)
		for j in 800:
			g._drive(1./60.)
			if g.distance>=8290.: break
		_check(g.road.course.split(g.distance),"arrive at split "+str(branch))
		var deck:AudioStreamPlayer=Audio.decks[Audio.current]
		var playback:=deck.get_stream_playback()
		for i in [0,1,3,4,2]:
			g.pilot.lateral=branch*g.Track.WING+g.Track.lane_x(i)
			g.pilot.velocity=0.
			for j in 24: g._drive(1./60.)
			_check(deck.stream==Audio.sounds[&"drive"] and deck.pitch_scale==1. and deck.get_stream_playback()==playback,"branch %d position %d keeps original music"%[branch,i])
		_key(KEY_W,false)

func _straight(at:float,back:int,ahead:int,label:String) -> void:
	var course=g.road.course
	var peak:=0.
	for offset in range(-back,ahead+1,2):
		peak=maxf(peak,absf(course.curvature(at+offset)))
	_check(peak<.00005,"%s at %.0f (-%d/+%d m) peak %.6f"%[label,at,back,ahead,peak])

func _opening() -> void:
	const DT:=1./60.
	g.begin_story(0,false,0.,431)
	g._launch()
	var fresh:int=g.profile.unlocked
	var pad:bool=g.pad
	g.pad=false
	g.profile.unlocked=1
	_check("W" in g.hud._lesson_hint(),"first start shows the throttle")
	for i in 180:
		Audio._physics_process(DT)
		g._physics_process(DT)
	_check(g.distance==g.Book.START and not g.events.active,"waiting on the grid cannot release a lesson")
	_key(KEY_W,true)
	var clear:=true
	var cells_at:=-1.
	var ferry_at:=-1.
	var steering:=false
	var flew:=false
	var landed:=false
	var peak_height:=0.
	for i in 60*24:
		Audio._physics_process(DT)
		g._physics_process(DT)
		if i==180:
			steering="A / D" in g.hud._lesson_hint()
			g.pad=true
			steering=steering and "左摇杆" in g.hud._lesson_hint()
			g.pad=false
		if g.events.carrier.ferry.visible and ferry_at<0.: ferry_at=i*DT
		for item in g.traffic.items:
			if item.active and item.mesh.visible:
				clear=clear and item.kind==&"cell"
				if cells_at<0.: cells_at=i*DT
		clear=clear and g.traffic.nearest(g.distance)==null and not g.tower.outer.started
		if g.Track.Dusk.airborne(g.distance):
			flew=true
			peak_height=maxf(peak_height,g.pilot.air)
			clear=clear and g.pilot.supported and not g.flight.message.is_empty()
		elif g.distance<g.Track.Dusk.LIP-370.:
			clear=clear and g.flight.message.is_empty() and g.pilot.air==0.
		elif g.distance>=g.Track.Dusk.BANK:
			landed=landed or (g.pilot.air==0. and not g.pilot.supported and g.pilot.touchdown)
		if i<60*14: clear=clear and g.events.active==null and g.tower.introduced.is_empty()
	_key(KEY_W,false)
	_check(steering and g.hud._lesson_hint().is_empty(),"one steering hint for the active device")
	_check(clear and g.arcade.hits==0,"clear first lesson, no obstacles, gates or challenge")
	_check(flew and peak_height>6.9 and landed and g.flight.landings==1,"W alone carries the hull across the canyon and lands once")
	_check(cells_at>=5. and ferry_at>=15. and ferry_at-cells_at>=7.,"W only, first visible cells %.2fs, ferry %.2fs"%[cells_at,ferry_at])
	_check(g.tower.heard.has(&"drop_l") and not g.tower.heard.has(&"ride_glow"),"announce only the visible delivery")
	g.profile.unlocked=fresh
	g.pad=pad

func _events() -> void:
	_opening()
	var e=g.events
	var tables:={}
	var rain:={}
	var protected:=true
	var clear:=true
	var repeatable:=true
	var p=g.pilot
	for code in 48:
		e.seed_id=code
		e.reset(true,0,3600.)
		var a=e.schedule[0]
		var b=e.schedule[1]
		tables[a.kind]=true
		clear=clear and a.kind in [e.DROP,e.CLOUDS] and a.start-e.WARNING>=g.Book.START+1700. and a.end()<6800.
		clear=clear and a.end()+e.WARNING<b.start and b.start>=g.Track.SPLIT
		var current=e.schedule.filter(func(item):return item.kind==e.TIDE)[0]
		clear=clear and current.start>=g.Book.BOOK[0][0][0]+700. and current.end()+600.<g.Book.BOOK[0][1][0]
		var signature:=[a.kind,a.start,a.side,b.start,b.side,b.phase]
		e.reset(true,0,3600.)
		a=e.schedule[0]
		b=e.schedule[1]
		repeatable=repeatable and signature==[a.kind,a.start,a.side,b.start,b.side,b.phase]
		for c in [1,2,3]:
			e.reset(true,c,c*10000.)
			for item in e.schedule:
				if item.start>=(c+1)*g.Book.LENGTH:
					protected=protected and item.end()<c*g.Book.LENGTH+g.Book.FINISH-300.
				if c==1:
					if item.kind in [e.BRIDGE,e.FALL]:
						protected=protected and item.start-420.>=14475. and item.end()<=15500.
					else: protected=protected and (item.end()<11400. or item.start>18400.)
				if c==2:
					if item.kind in [e.GRID,e.OMEN]: protected=protected and item.end()<25000.
					elif item.kind==e.PULSE: protected=protected and item.start-e.WARNING>27950. and item.end()<29000.
					else: protected=protected and item.start>29000.
				if c==3: protected=protected and (item.end()<36400. or item.start>g.Track.Skyway.CLOSE)
			if c==3:
				for zone in e.water:
					clear=clear and absf(zone.z)-zone.w>1.5 and absf(zone.z)+zone.w<g.Track.LIMIT and zone.x+zone.y<38100.
					for pad in e.pads:
						clear=clear and (zone.x>pad.x+pad.y or zone.x+zone.y<pad.x)
				rain[hash(e.water)]=true
		e.reset(true,4,40000.)
		protected=protected and not e.active and e.schedule.is_empty()
	_check(tables.size()==2 and rain.size()>40,"48 layouts include both clear openings and varied rain patterns")
	_check(clear and repeatable,"retry stability, dry through-lane and event spacing")
	_check(protected,"fork, bridge gaps, laser tunnel and finale protected")
	g.begin_story(0,false)
	e.seed_id=431
	e.reset(true,0,3600.)
	var drop=e.schedule[0]
	var tide=e.schedule[1]
	var pos:float=tide.start+tide.length*.45
	g.road.advance(pos,0.,0.,0.)
	e.step(pos,pos,0.)
	p.lateral=e.lanes.x
	var start:float=g.arcade.energy
	for i in 90: e.step(pos,pos,1./60.)
	_check(g.arcade.energy==start and not e.matching,"no energy while stopped")
	for lane in [-1,1]:
		p.lateral=e.lanes.x if lane<0 else e.lanes.y
		e.step(pos-2.,pos,1./60.)
		_check(e.matching and g.arcade.energy>start,"tide branch "+str(lane))
		start=g.arcade.energy
	p.lateral=(e.lanes.x+e.lanes.y)*.5
	e.step(pos-2.,pos,1./60.)
	_check(not e.matching and g.arcade.energy==start,"no invisible bridge across split")
	p.air=2.
	p.lateral=e.lanes.x
	e.step(pos-2.,pos,1./60.)
	_check(not e.matching and g.arcade.energy==start,"air clears surface reward")
	p.air=0.
	g.begin_story(0,false,drop.start-84.,431)
	var old:float=drop.start-84.
	for i in 85:
		pos=old+4.4
		g.road.advance(pos,0.,0.,0.)
		g.traffic.prev_x=p.lateral
		p.lateral=e.carrier.x_at((pos-drop.start)/drop.length)
		e.step(old,pos,1./60.)
		old=pos
	_check(e.carrier.taken==10 and e.carrier.released==10,"all ten cargo crossings paid once at 950 km/h")
	g.begin_story(3,false)
	for z in [e.water[0],e.pads[0]]:
		p.lateral=z.z
		e.surface(z.x+5.,p,g.arcade)
		_check(e.touches(e.pool_at,p.lateral)!=e.touches(e.pad_at,p.lateral),"one surface under hull at "+str(z.x))
	e.reset(true,-1,0.)
	var kinds:={}
	for s in range(0,82000,25):
		e._select(s)
		if e.active: kinds[e.active.kind]=true
	_check(kinds.size()==13 and e.schedule.size()<=4,"bounded endless event stream with all thirteen events")
	e.reset(false,-1,0.)
	_check(not e.carrier.visible and e.schedule.is_empty() and not e.active and e.convoy==0.,"clean reset")

func _physics_process(_dt:float) -> void:
	if g.phase==g.Phase.COUNTDOWN: return
	if mode=="line_fork_right" and _fork_right(): return
	if mode=="line_upper_bet" and _upper_bet(): return
	if road_reel:
		if g.events.matching and clip==0: charged_ticks+=1
		if g.traffic.drafting and g.events.convoy>.35: draft_ticks+=1
		if g.pilot.slide>0.: wet_ticks+=1
		if g.arcade.gate_time>0. and g.arcade.burst_source==&"pad": pad_ticks+=1
		if tick>=DURATIONS[clip]:
			print("REEL ",mode," driving=",not g.demo," hits=",g.arcade.hits," rails=",rails," ride=",charged_ticks," cargo=",g.events.carrier.taken," wake=",draft_ticks)
			_check(not g.demo and g.phase==g.Phase.RUNNING,"keyboard "+mode)
			if clip==0: _check(charged_ticks>=90,"rides a live current")
			if clip==1: _check(g.events.carrier.taken>=6,"catches the falling cargo")
			if clip==2: _check(draft_ticks>=20,"takes a convoy slipstream")
			if clip==3: _check(wet_ticks>0 and pad_ticks>0,"water to boost strip %d / %d ticks"%[wet_ticks,pad_ticks])
			clip+=1
			if clip==CLIPS.size():
				set_physics_process(false)
				g.set_physics_process(false)
				if failures: get_tree().quit(failures)
				else: Audio.finish_capture()
				return
			mode=CLIPS[clip]
			chapter=[0,0,1,3][clip]
			end_chapter=chapter
			_start()
			if g.phase==g.Phase.COUNTDOWN: return
	if mode=="line_show" and tick>=REEL_LENGTHS[chapter]:
		print("SHOW CUT ",chapter+1," frame=",Engine.get_physics_frames()," rails=",rails," exits=",releases," lifts=",takeoffs)
		for code in BUTTONS.values(): _key(code,false)
		if chapter==end_chapter:
			set_physics_process(false)
			g.set_physics_process(false)
			Audio.finish_capture()
			return
		chapter+=1
		_start()
		if g.phase==g.Phase.COUNTDOWN: return
	# River and inversion captures end just after the branches merge.
	# The full keyboard take continues through the outer sectors to CROSS.
	var river_shot:=sky_sign!=0. or mode=="line_river"
	var merged:bool=river_shot and g.distance>=g.Track.Skyway.CLOSE+70. and g.phase==g.Phase.RUNNING
	if merged or g.phase!=g.Phase.RUNNING or tick>18000:
		var ok:bool=merged if river_shot else g.phase in [g.Phase.CROSS,g.Phase.ENDING]
		print("RUN ",chapter+1," done=",ok," ticks=",tick," hits=",g.arcade.hits," rails=",rails," lifts=",takeoffs," exits=",releases," gates=",g.arcade.gates," top=",roundi(g.arcade.peak_speed*3.6)," manual=",not g.demo)
		if not ok or g.demo: failures+=1
		_check(landed_hits==0,"landing without rail scrape chapter "+str(chapter+1))
		if mode=="line_film":
			_check(g.elapsed>=120. and g.elapsed<=300.,"two to five minutes on the keyboard")
			_check(g.night.won and g.night.hits==g.night.target_count(),"all final contacts from recorded keys")
		if sky_sign!=0.:
			_check(inverted_time>=60 and rolled_back,"inverted driving and upright return, ticks %d"%inverted_time)
			_check(branch_exits==1 and rails==0 and g.arcade.hits==0,"one clean split and merge")
			_check(screen_alignment>.97 and max_view_step<6.,"screen right %.4f and max rotation %.3f deg/tick"%[screen_alignment,max_view_step])
			if mode.begins_with("line_invert"):
				_check(signs.x< -5. and signs.y>5.,"left and right control during inversion "+str(signs))
				_check(g.traffic.rank>=3,"main deck racers pull ahead on the slower inverted route")
			else:
				_check(overhead_ticks>=24 and overhead_field.size()>=2,"main deck rivals in upper view %d for %d ticks"%[overhead_field.size(),overhead_ticks])
				_check(g.arcade.peak_speed*3.6>940.,"top speed approach")
		if mode=="line_river": _check(rails==0 and g.arcade.hits==0,"river keyboard take stays clear of traffic and rails")
		_check(original_music,"original music throughout chapter "+str(chapter+1))
		if chapter==end_chapter:
			set_physics_process(false)
			g.set_physics_process(false)
			# Give recorded river runs the same audio drain as the full film.
			if (mode in ["line_film","line_river"] or sky_sign!=0.) and failures==0: Audio.finish_capture()
			else: get_tree().quit(failures)
			return
		chapter+=1
		_start()
		if g.phase==g.Phase.COUNTDOWN: return
	var deck:AudioStreamPlayer=Audio.decks[Audio.current]
	original_music=original_music and deck.stream==Audio.sounds[g.Book.MUSIC[chapter]] and deck.pitch_scale==1.
	var p=g.pilot
	if sky_sign!=0.:
		var arm:bool=g.road.course.overhead(g.distance) and absf(p.lateral)>g.Track.HALF
		if on_arm and not arm: branch_exits+=1
		on_arm=arm
		if g.distance>=38500. and g.distance<39600.:
			var view:Basis=g.camera.basis
			if previous_view!=Basis.IDENTITY:
				max_view_step=maxf(max_view_step,rad_to_deg(view.get_rotation_quaternion().angle_to(previous_view.get_rotation_quaternion())))
			previous_view=view
			screen_alignment=minf(screen_alignment,view.x.dot(p.basis.x))
		if p.basis.y.y<-.995 and g.road.course.branch(g.distance,p.lateral)==sky_sign:
			inverted_time+=1
			signs.x=minf(signs.x,p.velocity)
			signs.y=maxf(signs.y,p.velocity)
			var visible_rivals:=0
			for rival in g.traffic.rivals:
				if not rival.live or not rival.root.visible or absf(rival.x)>g.Track.HALF: continue
				var local:Vector3=g.camera.to_local(rival.root.global_position)
				if local.z>=-10. or local.z< -110.: continue
				var half:float=-local.z*tan(deg_to_rad(g.camera.fov*.5))
				if local.y<half*.13 or local.y>half*.86 or absf(local.x)>half*1.45: continue
				if rival.root.global_basis.y.dot(g.camera.global_basis.y)>-.93: continue
				overhead_field[rival.grid]=true
				visible_rivals+=1
			if visible_rivals>=2: overhead_ticks+=1
		if inverted_time>0 and g.distance>g.Track.Skyway.JOIN+25. and p.basis.y.y>.99:
			rolled_back=true
	if flying!=(p.air>0.):
		flying=not flying
		if flying: takeoffs+=1
		else: last_landing=tick
		print("AIR ",chapter+1," ",tick," ",("up" if flying else "down")," ",roundi(g.distance)," x=",snappedf(p.lateral,.01)," speed=",roundi(g.speed*3.6)," drift=",snappedf(p.drift_turn,.01))
	if prev_lock<p.rail_lock: rails+=1
	prev_lock=p.rail_lock
	if p.release>0 and g.arcade.stop<=0.: releases+=1
	if tick%30==0:
		if mode in ["line_tide","line_pack","line_delivery"] and g.events.active:
			var e=g.events
			print("TRACE ",tick," s=",roundi(g.distance)," x=",snappedf(p.lateral,.1)," tide=",e.lanes.snapped(Vector2.ONE*.1)," ride=",snappedf(e.ride,.1)," cargo=",e.carrier.taken," x=",snappedf(e.carrier.x_at((g.distance-e.active.start)/e.active.length),.1)," racers=",g.traffic.rivals.map(func(r):return [roundi(r.s-g.distance),roundi(r.x)]))
		print("POS %d %d %d %.2f %d %.2f %d %d %.1f %d"%[chapter+1,tick,roundi(g.distance),p.lateral,roundi(g.speed*3.6),g.road.course.turn_at(g.distance,p.lateral)/g.Track.MAX_CURVATURE,p.bank_level,g.arcade.energy,p.air,int(p.upper)])
	if mode=="line_hover":
		if tick==78: _check(p.shell.rotation.z>.14 and p.shell.rotation.y>.08,"left bank and yaw")
		if tick==160: _check(p.shell.rotation.z<-.14 and p.shell.rotation.y<-.08,"right bank and yaw")
		if tick==232: _check(p.idle_rev>.8 and p.power>.62,"empty tank rev")
		if tick==336: _check(p.idle_rev>.4 and p.shell.rotation.z>.14 and Audio.idle_load>.6,"held simultaneous inputs")
		if tick==962:
			_check(absf(p.shell.rotation.z)<.02 and p.idle_rev==0.,"settles to neutral")
			_check(g.distance==g.Book.START and p.lateral==0. and g.speed==0. and g.arcade.energy==0. and not g.departed and original_music,"idle keyboard take")
			print("HOVER CHECK failures=",failures)
			set_physics_process(false)
			if failures>0: get_tree().quit(1)
			else: Audio.finish_capture()
			return
	if mode=="line_stunts" and tick>=4160:
		_check(g.tower.heard.has(&"rock_ok") and g.tower.heard.has(&"rev_cut") and g.tower.heard.has(&"rev_pair"),"moving seat and engine duet")
		_check(g.tower.heard.has(&"stunt_launch") and not g.tower.heard.has(&"stunt_zero"),"launch spoils the live commentary")
		print("STUNT TAKE failures=",failures)
		set_physics_process(false)
		if failures>0: get_tree().quit(1)
		else: Audio.finish_capture()
		return
	if keys.has(tick):
		for code in keys[tick]:
			_key(absi(code),code>0)
			if absi(code)==KEY_W: replay_gas=code>0
	# Focus changes release synthetic keys during a long movie capture.
	if mode=="line_show" and replay_gas and not Input.is_action_pressed("gas"):
		_key(KEY_W,true)
	tick+=1

# Scan the actual corrected actor ranges, including the approach of moving
# vehicles. A convoy below its own high road is on another physical level.
func _clear_strips() -> void:
	var d=g.traffic
	var ev=g.events
	var tested:=0
	for c in 4:
		for layout in [431,0,1,2,5,-1]:
			var spans:Array[Vector2]=[]
			var obstacles:={}
			var pickups:={}
			if layout<0:
				g.begin_express(c)
			else:
				g.begin_story(c,false,0.,layout)
				for e in ev.schedule:
					if e.kind in [ev.TIDE,ev.BRIDGE,ev.TITAN]: spans.append(Vector2(e.start,e.end()))
				for pad in ev.pads: spans.append(Vector2(pad.x,pad.x+pad.y))
			for s in range(int(g.distance),int(d.origin)+int(g.Book.FINISH),10):
				g.road.course.advance(s)
				d._score(s,264.)
				for item in d.items:
					if not item.active: continue
					pickups[item.s]=item.kind
					if s>item.s: item.active=false
				for car in d.actors:
					if not car.active or car.grid>=0: continue
					if s<=car.anchor: continue
					if car.express_ramp:
						spans.append(Vector2(car.anchor+g.flight.START,car.anchor+g.flight.EXIT))
					elif layout>=0 or g.Book.LINK_BOOK[c][car.serial][1]!="F":
						var tail:float=98. if car.ramp_truck else car.depth
						obstacles[car.anchor]=Vector2(car.anchor-car.lead*car.ratio-car.depth,car.anchor+tail)
					d._retire(car)
			if layout<0:
				var ramps:int=g.Book.LINK_BOOK[c].filter(func(cue):return cue[1]=="F").size()
				_check(spans.size()==ramps,"all elevated lanes checked on link "+str(c+1))
			for span in spans:
				tested+=1
				for at in pickups:
					if at>=span.x and at<=span.y: _check(false,"%s at %d on %s, layout %s"%[pickups[at],at,span,layout])
				for at in obstacles:
					var bounds:Vector2=obstacles[at]
					if bounds.x<=span.y and bounds.y>=span.x: _check(false,"actor at %d on %s, layout %s"%[at,span,layout])
	_check(tested>40,"checked %d boost strips across four cities and all links"%tested)

func _map() -> void:
	_clear_strips()
	var d=g.traffic
	var ramps:=0
	var portals:=0
	_check(g.Track.LIMIT>10.5 and g.Track.HALF-g.Track.LIMIT>1.9,"usable shoulders on both edges")
	for c in 4:
		g.begin_story(c,false)
		var seen:={}
		var gates:={}
		for s in range(int(g.distance),int(d.origin+g.Book.FINISH),20):
			g.road.advance(s,0.,0.,0.)
			d._score(s,264.)
			for item in d.items:
				if item.active and item.kind==&"gate" and not gates.has(item.s):
					gates[item.s]=true
					_straight(item.s,5,165,"gate")
				if item.active and s>item.s: item.active=false
			for e in d.actors:
				if not e.active or e.grid>=0: continue
				if not seen.has(e.anchor):
					seen[e.anchor]=true
					var type:String="ramp" if e.ramp_truck else ("portal" if e.portal else str(e.kind))
					print("CUE ",c+1," ",e.serial," ",type," ",int(e.anchor)," ",e.x)
					if type=="ramp":
						ramps+=1
						_straight(e.anchor,45,292,"ramp")
					if type=="portal":
						portals+=1
						_straight(e.anchor,150,160,"portal")
				if s>e.anchor: d._retire(e)
			if c==1:
				for bar in g.road.HURDLES:
					if s==floori((bar+g.road.HIGH)/20.)*20-200: _straight(g.road.HIGH+bar,150,160,"sky")
				for gap in g.road.GAPS:
					if s==gap-200.: _straight(gap,170,170,"gap")
			if c==3:
				for pad in g.Book.PAD_STARTS:
					if s==30000+floori(pad/20.)*20: _straight(30000.+pad,5,200,"pad")
		var replaced:=0
		for gate in g.Book.BOOSTS[c]:
			var at:float=c*10000.+gate
			if g.events.protected_at(at) or g.events.overlaps_strip(at,at):
				replaced+=1
				_check(not gates.has(at) and not d.race_gates.has(at),"reserved segment has no gate for either driver")
		_check(d.next_id==g.Book.BOOK[c].size() and gates.size()+replaced==g.Book.BOOSTS[c].size(),"complete schedule "+str(c+1))
	# Four grid ramps were cleared before the first fork and a rain ramp
	# is replaced by an elevated road. All remaining launches are playable.
	_check(ramps==26 and portals==10,"checked %d launches and %d portals"%[ramps,portals])
	for i in range(1,g.road.HURDLES.size()):
		_check((g.road.HURDLES[i]-g.road.HURDLES[i-1])/g.Arcade.FLOW_SPEED>1.3,"time to change lanes at 950 km/h")
	g.begin_story(4)
	var flat:=true
	for s in range(40000,61000,5):
		g.road.advance(s,0.,0.,0.)
		if g.road.course.curvature(s)!=0.: flat=false
	_check(flat,"boss runway and final gates")

# Low shields, she calls the right bridge, he drifts left until she shouts, then corrects.
func _fork_right() -> bool:
	var t=g.tower
	var called:bool=t.heard.has(&"right") or t.heard.has(&"right_short")
	var open:bool=t.chosen==t.NONE
	_key(KEY_A,open and t.plan==1 and not called)
	_key(KEY_D,open and called)
	if t.chosen==t.NONE or g.distance<g.Track.SPLIT+300. or Audio.radio_left>0.: return false
	for code in BUTTONS.values(): _key(code,false)
	print("FORK RIGHT plan=",t.plan," chosen=",t.chosen," heard=",t.heard.keys())
	_check(t.plan==1 and called and t.chosen==1,"right call and correction")
	set_physics_process(false)
	g.set_physics_process(false)
	if failures>0: get_tree().quit(1)
	else: Audio.finish_capture()
	return true

# Ride the elevated deck on her right so she offers the three-bar bet, then settle it.
func _upper_bet() -> bool:
	var t=g.tower
	var x:float=g.pilot.lateral
	var steering:bool=g.distance<g.road.HIGH+2600.
	_key(KEY_D,steering and x<3.8)
	_key(KEY_A,steering and x>5.2)
	var settled:=false
	for id in [&"upper_win",&"upper_lose",&"bars_all",&"bars_mirror",&"bars_bail"]:
		if t.heard.has(id): settled=true
	if not (settled and Audio.radio_left<=0.) and g.distance<g.road.HIGH+5000.: return false
	for code in BUTTONS.values(): _key(code,false)
	print("UPPER BET heard=",t.heard.keys()," bet=",t.wager," hurdles=",t.hurdles)
	_check(t.heard.has(&"upper_bet") and settled,"bet offered and settled")
	set_physics_process(false)
	g.set_physics_process(false)
	if failures>0: get_tree().quit(1)
	else: Audio.finish_capture()
	return true
