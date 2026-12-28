/// 家裡可以互動的東西。前 99 項會收進圖鑑，最後三項是特殊目標。
nonisolated enum Thing: String, CaseIterable, Codable {
    // 書房
    case door, light, air, fan, cabinet, drawer, wood, basket, curtain, window, chair, desk
    case screen, bar, keyboard, mouse, buds, minifan, clock, cup, towel, speaker, charge, laptop
    case phones, pc, manga, rack, peg, pom, router, grass, cloth, shelfbooks, headstand, gamepad
    case `switch`, capsule, wicker, mat, dry, docs, bigbox
    // 玄關
    case maindoor, shoe, fmir, coat, umb, icom
    // 客廳
    case tv, sofa, table, monst, flamp, vinyl, tank, piano, games, ac, lcur, clockw
    // 陽台
    case view, washer, laundry, flowers, scope, chime, stool
    // 走廊
    case console, pics, brk, nl, bot
    // 主臥
    case bed, lamp, alarm, robe, dresser, bean, bwin, plantb
    // 浴室
    case tub, show, toilet, vanity, towelr, duck, hamper
    // 餐廚
    case fridge, ksink, cooker, mw, stove, coffee, dining, pend, water, snack, trash
    // 書桌與層架的特寫入口、小紫
    case deskview, shelf, cat
}

nonisolated struct Item {
    let thing: Thing
    let room: RoomID
    let name, text: String
}

/// 圖鑑內容，順序就是圖鑑裡的順序。
nonisolated enum Catalog {
    static let items: [Item] = [
        // 書房
        Item(thing: .door, room: .study, name: "書房門", text: "深色木門。影片就是站在這裡開始拍的。"),
        Item(thing: .light, room: .study, name: "電燈開關", text: "米黃色的老開關，每個房間都有一個。關燈以後，螢幕和小夜燈會變得很明顯。"),
        Item(thing: .air, room: .study, name: "空氣清淨機", text: "白色圓筒，頂部有一圈螺旋出風口，一進門就看得到。"),
        Item(thing: .fan, room: .study, name: "立扇", text: "長春花藍的立扇，底座貼著一張圓貼紙。冬天也沒有收起來。"),
        Item(thing: .cabinet, room: .study, name: "木書櫃", text: "三扇玻璃門的實木書櫃，書和紙盒都塞在裡面。"),
        Item(thing: .drawer, room: .study, name: "抽屜與下櫃", text: "波浪邊的下櫃配三個抽屜。影片沒拍到裡面，內容是我自己放的。"),
        Item(thing: .wood, room: .study, name: "雕花木椅", text: "椅背刻著一朵花，椅面放了透明壓克力架，暫時沒有人坐。"),
        Item(thing: .basket, room: .study, name: "藍色籃子", text: "塑膠籃裡堆著文件和本子，乖乖待在牆角。"),
        Item(thing: .curtain, room: .study, name: "窗簾", text: "米白底的古典杯紋窗簾，一格一格都是小獎盃和花瓶。"),
        Item(thing: .window, room: .study, name: "書房的窗", text: "把窗簾拉開，光就會照進來。白天、黃昏、夜晚，三種樣子都好看。"),
        Item(thing: .chair, room: .study, name: "網布工學椅", text: "全黑網布加頭枕。坐上去以後按任意鍵，就會開始寫程式。"),
        Item(thing: .desk, room: .study, name: "升降桌", text: "淺橡木桌面、黑色鋼腳，中間鋪一大張灰米色桌墊。"),
        Item(thing: .screen, room: .study, name: "大螢幕", text: "佔滿半張桌子的大螢幕。影片拍到的那一刻，畫面正停在 0.0173。"),
        Item(thing: .bar, room: .study, name: "螢幕掛燈", text: "掛在螢幕上緣的長條燈，光只落在桌面。關掉大燈再看最清楚。"),
        Item(thing: .keyboard, room: .study, name: "機械鍵盤", text: "白殼、米色與深灰鍵帽，再點幾顆橘色，前面墊著透明手托。"),
        Item(thing: .mouse, room: .study, name: "白色滑鼠", text: "輕巧的白色滑鼠，放在一片透明滑鼠墊上。"),
        Item(thing: .buds, room: .study, name: "耳機充電盒", text: "小小一顆白色圓角方塊，桌上最容易弄丟的東西。"),
        Item(thing: .minifan, room: .study, name: "桌上小風扇", text: "白色迷你風扇，就放在紙杯旁邊。"),
        Item(thing: .clock, room: .study, name: "電子鐘", text: "白色小電子鐘。影片裡是 23:10，切到夜晚就會回到那一刻。"),
        Item(thing: .cup, room: .study, name: "紅綠紙杯", text: "很有過節氣氛的飲料杯，乖乖放在螢幕旁邊。大概已經涼了。"),
        Item(thing: .towel, room: .study, name: "毛巾底下", text: "淡藍色毛巾蓋著一個方方的東西，影片沒拍到底下是什麼。你知道就好。"),
        Item(thing: .speaker, room: .study, name: "三腳圓喇叭", text: "深色布面的圓喇叭，站在三支小木腳上。"),
        Item(thing: .charge, room: .study, name: "無線充電座", text: "白色圓盤充電座，腳邊捲著一條黑色充電線。"),
        Item(thing: .laptop, room: .study, name: "直立筆電", text: "闔起來直立收著的深灰色筆電，把桌面讓給大螢幕。"),
        Item(thing: .phones, room: .study, name: "木頭梁耳機", text: "棕色頭梁的耳罩式耳機，掛在黑色耳機架上。"),
        Item(thing: .pc, room: .study, name: "桌下主機", text: "站在桌子底下的黑色主機，兩側有散熱縫，摸起來溫溫的。"),
        Item(thing: .manga, room: .study, name: "角落的漫畫", text: "一整排書背整齊的漫畫，旁邊站著另一支耳機，還有掌機的盒子。"),
        Item(thing: .rack, room: .study, name: "黑鐵層架", text: "角落的鐵架，下層塞著皮革包、背包和收納盒。"),
        Item(thing: .peg, room: .study, name: "洞洞板", text: "白色洞洞板掛著筆筒和小層板，板上有幾個罐子和一盆小綠球。"),
        Item(thing: .pom, room: .study, name: "粉紫毛球", text: "掛在窗簾旁邊的毛茸茸圓球，手感應該很好。"),
        Item(thing: .router, room: .study, name: "白色路由器", text: "白色高塔型路由器，底部亮著一顆小綠燈。網路正常，沒有藉口了。"),
        Item(thing: .grass, room: .study, name: "小盆草", text: "又高又挺的綠草盆栽，底下墊著一塊木頭切片。"),
        Item(thing: .cloth, room: .study, name: "蓋著布的黑盒", text: "黑色長條盒上披著一塊灰白擦拭布，看起來很珍惜。"),
        Item(thing: .shelfbooks, room: .study, name: "厚書三本", text: "兩本白的、一本深藍的，厚到可以當書擋。"),
        Item(thing: .headstand, room: .study, name: "銀色耳機架", text: "銀色金屬架上掛了兩支黑色耳機。這間書房的耳機比人的耳朵多很多。"),
        Item(thing: .gamepad, room: .study, name: "遊戲手把", text: "一白一黑兩支手把，隨時可以找人對打。"),
        Item(thing: .switch, room: .study, name: "網路交換器", text: "黑色小盒子，一排綠燈閃個不停，前面的線多到像瀑布。"),
        Item(thing: .capsule, room: .study, name: "白色膠囊", text: "膠囊造型的白色小東西，正面有個孔。我認不出來是什麼，等你告訴我。"),
        Item(thing: .wicker, room: .study, name: "藤編小籃", text: "最下層的藤編籃，專收零零碎碎的東西。"),
        Item(thing: .mat, room: .study, name: "瑜珈墊", text: "灰的、鼠尾草綠的、軟木色的，總共捲了四捲疊在防潮箱旁邊。"),
        Item(thing: .dry, room: .study, name: "防潮箱", text: "黑色防潮箱，玻璃門上有圓形濕度計。裡面沒拍到，所以先空著。"),
        Item(thing: .docs, room: .study, name: "文件夾", text: "透明夾裡的白色文件，右上角貼著一張黃色圓貼紙。"),
        Item(thing: .bigbox, room: .study, name: "耳機大紙盒", text: "黑白配色的大盒子，上面再疊一個綠色長盒。盒子捨不得丟，我懂。"),
        // 玄關
        Item(thing: .maindoor, room: .entry, name: "大門", text: "兩道鎖都鎖得好好的。小紫找齊、圖鑑看完，就能打開它出門，看結局。"),
        Item(thing: .shoe, room: .entry, name: "鞋櫃", text: "上面的小碟子專門放鑰匙。找不到鑰匙的時候，它通常不在這裡。"),
        Item(thing: .fmir, room: .entry, name: "穿衣鏡", text: "出門前最後一關。現在照到的是穿室內拖的你。"),
        Item(thing: .coat, room: .entry, name: "衣帽架", text: "一件外套、一個帆布包，還有一頂紅色毛線帽。帽子可以借你戴。"),
        Item(thing: .umb, room: .entry, name: "雨傘桶", text: "兩支傘。明明買過五支，另外三支應該在別人家過得很好。"),
        Item(thing: .icom, room: .entry, name: "對講機", text: "樓下大門的對講機。按了只有雜音，今天應該不會有包裹。"),
        // 客廳
        Item(thing: .tv, room: .living, name: "電視", text: "第一台永遠在播草原和羊，第二台是存到一半的平台遊戲，第三台的氣象會跟著窗外變。"),
        Item(thing: .sofa, room: .living, name: "沙發", text: "湖水綠的雙人沙發。坐下去就很難站起來，這是設計上的特色。"),
        Item(thing: .table, room: .living, name: "茶几", text: "茶壺、兩只杯子、遙控器，還有一本翻到一半的雜誌。"),
        Item(thing: .monst, room: .living, name: "大龜背芋", text: "葉子比臉還大，照顧得很好。躲在它後面，幾乎沒有人會發現。"),
        Item(thing: .flamp, room: .living, name: "落地燈", text: "只開這一盞的時候，客廳最像週末。"),
        Item(thing: .vinyl, room: .living, name: "黑膠唱機", text: "下面塞滿唱片。走遠一點音樂會變小，它真的只在客廳播。"),
        Item(thing: .tank, room: .living, name: "魚缸", text: "三條橘色小魚加一條藍的。你一靠近牠們就集合，不是想你，是餓了。"),
        Item(thing: .piano, room: .living, name: "電子琴", text: "兩個八度的電子琴，跟著紅點彈就是〈小星星〉。譜架上那兩張譜難多了，先不要勉強。"),
        Item(thing: .games, room: .living, name: "桌遊櫃", text: "盒子一盒比一盒大，最難的永遠是湊到四個人。"),
        Item(thing: .ac, room: .living, name: "冷氣", text: "設定二十六度，配電風扇。這是寫在很多人家牆上的共識。"),
        Item(thing: .lcur, room: .living, name: "落地窗簾", text: "珊瑚色的落地窗簾。拉上以後，客廳地板上的光就會少掉兩塊。"),
        Item(thing: .clockw, room: .living, name: "掛鐘", text: "木框圓鐘，安靜的時候滴答聲會特別大。"),
        // 陽台
        Item(thing: .view, room: .balc, name: "夜景", text: "陽台的一整片天空。雲會飄、鳥會飛，晚上運氣好還看得到流星。"),
        Item(thing: .washer, room: .balc, name: "洗衣機", text: "半夜洗衣服會吵到鄰居，所以這台設定成最小聲的行程。"),
        Item(thing: .laundry, room: .balc, name: "曬衣桿", text: "白襯衫、牛仔褲、一件小紅衣和條紋毛巾。摸起來還有一點點濕。"),
        Item(thing: .flowers, room: .balc, name: "花架", text: "六盆花分兩層，每一盆都有自己的脾氣。澆水請挑傍晚以後。"),
        Item(thing: .scope, room: .balc, name: "望遠鏡", text: "黃銅色的小望遠鏡。白天、黃昏、夜晚各藏了三樣東西，拜託不要對著別人家。"),
        Item(thing: .chime, room: .balc, name: "風鈴", text: "藍色玻璃風鈴，底下掛著一張寫了願望的紙。字已經被太陽曬淡了。"),
        Item(thing: .stool, room: .balc, name: "小圓桌", text: "剛好放得下一杯咖啡和一個放空的晚上。"),
        // 走廊
        Item(thing: .console, room: .hall, name: "電話桌", text: "紅色的轉盤電話，旁邊插著三朵花。小紫好像知道這支電話的號碼。"),
        Item(thing: .pics, room: .hall, name: "牆上的畫", text: "一張夕陽、一張盆栽，還有一張小紫的肖像。畫家把牠畫得很有自信。"),
        Item(thing: .brk, room: .hall, name: "電箱", text: "整個家的總開關。一次全開很壯觀，電費單也是。"),
        Item(thing: .nl, room: .hall, name: "小夜燈", text: "插在牆角的小夜燈，半夜走去廚房全靠它。"),
        Item(thing: .bot, room: .hall, name: "掃地機器人", text: "很認真，但每次都從同一個地方開始掃。撞到你會自己轉彎。"),
        // 主臥
        Item(thing: .bed, room: .bed, name: "雙人床", text: "棉被剛曬過。躺下去閉上眼睛，再張開就是另一個時間了。"),
        Item(thing: .lamp, room: .bed, name: "床頭燈", text: "布罩小檯燈，光線剛好夠看十頁書，第十一頁就會睡著。"),
        Item(thing: .alarm, room: .bed, name: "鬧鐘", text: "設定在六點半。貪睡鍵的漆已經磨掉了。"),
        Item(thing: .robe, room: .bed, name: "衣櫃", text: "打開以後可以換衣服，一共五套。走開它就會自己關上。"),
        Item(thing: .dresser, room: .bed, name: "五斗櫃", text: "橡木五斗櫃，上面是圓鏡和幾瓶用到一半的保養品。"),
        Item(thing: .bean, room: .bed, name: "懶骨頭", text: "坐下去會發出很長的一聲「噗」。旁邊那本紅色的書停在第 42 頁。"),
        Item(thing: .bwin, room: .bed, name: "臥室的窗", text: "躺在床上就看得到天空。想賴床的時候，窗簾一定要先拉上。"),
        Item(thing: .plantb, room: .bed, name: "盆栽", text: "每個星期轉四分之一圈，它才不會一直往窗戶的方向歪。"),
        // 浴室
        Item(thing: .tub, room: .bath, name: "浴缸", text: "有獸腳的老式浴缸。泡完澡走出來，地板會留下一串濕腳印。"),
        Item(thing: .show, room: .bath, name: "浴簾", text: "薄荷綠的浴簾。拉上的時候，總會忍不住想後面有沒有人。"),
        Item(thing: .toilet, room: .bath, name: "馬桶", text: "功能正常，水聲很有自信。看完請記得把蓋子蓋上。"),
        Item(thing: .vanity, room: .bath, name: "洗手台", text: "牙刷兩支、洗手乳一罐。鏡子擦得很乾淨，清楚到有點殘忍。"),
        Item(thing: .towelr, room: .bath, name: "毛巾架", text: "一條橘紅、一條米白，曬過太陽的那種蓬。"),
        Item(thing: .duck, room: .bath, name: "黃色小鴨", text: "呱。浴室裡位階最高的成員，也是除錯時最好的聽眾。"),
        Item(thing: .hamper, room: .bath, name: "洗衣籃", text: "藤編洗衣籃，永遠是八分滿。洗完，它又八分滿了。"),
        // 餐廚
        Item(thing: .fridge, room: .kit, name: "冰箱", text: "門上貼著購物清單。半夜打開它，裡面的東西和十分鐘前一樣，除了布丁。"),
        Item(thing: .ksink, room: .kit, name: "廚房水槽", text: "碗盤洗好了立在架子上滴水。今天輪到誰洗的，不重要。"),
        Item(thing: .cooker, room: .kit, name: "綠色電鍋", text: "外鍋加一杯水，按下去，什麼都會熟。出國的人最想念的就是它。"),
        Item(thing: .mw, room: .kit, name: "微波爐", text: "四秒就會叮。大家總在它叮之前一秒把門打開。"),
        Item(thing: .stove, room: .kit, name: "瓦斯爐", text: "紅色湯鍋裡是滷味，煮到鍋蓋開始跳就可以盛一碗。離開前要記得關火。"),
        Item(thing: .coffee, room: .kit, name: "手沖咖啡", text: "濾杯、磨豆機、木頭砧板排成一排。不管幾點，都有理由沖一杯。"),
        Item(thing: .dining, room: .kit, name: "餐桌", text: "四張椅子、兩副餐具，水果盤裡有蘋果、橘子、芭樂和一根香蕉。"),
        Item(thing: .pend, room: .kit, name: "餐桌吊燈", text: "橘色燈罩把光收在桌面上，菜看起來會比較好吃。"),
        Item(thing: .water, room: .kit, name: "開飲機", text: "紅色熱水、藍色冷水。深夜走到廚房的理由，十次有八次是它。"),
        Item(thing: .snack, room: .kit, name: "零食櫃", text: "洋芋片、蝦餅、米果、海苔，下面兩門是不能說的庫存。"),
        Item(thing: .trash, room: .kit, name: "垃圾桶", text: "踩下去蓋子會開，放開會關。如果音樂響了，就要趕快拿下樓。"),
    ]
    static let byThing = Dictionary(uniqueKeysWithValues: items.map { ($0.thing, $0) })
    static func items(in room: RoomID) -> [Item] { items.filter { $0.room == room } }
}
