(function(){
  'use strict';
  var technologies=[
    {year:1984,title:'个人计算机与图形界面',unlock:'兼容机、电脑配件、桌面软件',source:'IBM PC 与 Macintosh 时代'},
    {year:1985,title:'中文信息处理硬件',unlock:'汉卡与中文输入输出设备',source:'中文微机应用普及'},
    {year:1989,title:'中文文字处理与万维网萌芽',unlock:'文字处理软件、联网软件研究',source:'WPS 发布；CERN 提出万维网'},
    {year:1993,title:'多媒体与开放万维网',unlock:'多媒体电脑、光盘软件、网站工具',source:'CERN 将 Web 软件开放'},
    {year:1994,title:'中国全功能接入互联网',unlock:'网络设备、互联网软件与在线服务',source:'中国 64K 国际专线开通'},
    {year:2000,title:'闪存与便携计算',unlock:'U 盘、笔记本与门户软件',source:'便携存储进入消费市场'},
    {year:2001,title:'宽带与网络游戏',unlock:'ADSL、网吧系统和网络游戏',source:'宽带接入推动在线内容'},
    {year:2007,title:'多点触控智能手机',unlock:'智能手机与移动互联网产品',source:'iPhone 发布'},
    {year:2009,title:'中国进入 3G 商用期',unlock:'3G 终端与移动应用',source:'工业和信息化部发放 3G 牌照'},
    {year:2010,title:'移动操作系统、平板与云服务',unlock:'移动方案、平板与云订阅',source:'移动计算生态成形'},
    {year:2013,title:'中国进入 4G 商用期',unlock:'4G 终端与移动支付',source:'TD-LTE 牌照发放'},
    {year:2015,title:'物联网、无人机与智能穿戴',unlock:'IoT 设备、无人机与穿戴产品',source:'智能硬件进入规模市场'},
    {year:2016,title:'消费级 VR 与电竞产业',unlock:'VR 设备、VR 内容和电竞整机',source:'沉浸式内容与电竞增长'},
    {year:2017,title:'小程序与语音交互',unlock:'小程序服务与智能音箱',source:'轻应用和智能语音普及'},
    {year:2019,title:'中国进入 5G 商用期',unlock:'5G CPE 与高速移动终端',source:'工业和信息化部发放 5G 牌照'},
    {year:2020,title:'云游戏与边缘 AI',unlock:'云游戏服务与 AI 推理设备',source:'云端算力加速产品化'},
    {year:2021,title:'AI 辅助编程',unlock:'AI 编程助手',source:'生成式模型进入开发工具'},
    {year:2022,title:'对话式生成 AI',unlock:'生成式 AI 应用研发',source:'ChatGPT 公开发布'},
    {year:2024,title:'AI PC、Wi-Fi 7 与空间计算',unlock:'AI PC、Wi-Fi 7、空间计算终端',source:'新一代端侧计算产品发布'},
    {year:2025,title:'可执行任务的 AI 智能体',unlock:'AI 智能体平台',source:'AI 从回答走向执行'},
    {year:2026,title:'端云协同智能产品期',unlock:'延续已商业化的 AI、智能体与机器人方向',source:'游戏时间线终点，不虚构未来突破'}
  ];
  var products=[
    {id:'calc',name:'电子计算器',category:'办公电子',type:'hardware',platform:'terminal',from:1984,to:1992,retail:80,rate:.70,desc:'低门槛办公电子产品。'},
    {id:'pc',name:'兼容个人电脑',category:'个人电脑',type:'hardware',platform:'desktop',from:1984,to:2005,retail:5000,rate:.65,desc:'围绕通用架构组装与兼容。'},
    {id:'keyboard',name:'办公键盘套装',category:'电脑配件',type:'hardware',platform:'desktop',from:1984,to:2000,retail:460,rate:.48,desc:'早期微机的基础输入设备。'},
    {id:'printer',name:'针式打印机',category:'办公设备',type:'hardware',platform:'terminal',from:1984,to:2001,retail:1980,rate:.65,desc:'票据与办公输出设备。'},
    {id:'xtparts',name:'XT/286 配件板卡',category:'电脑配件',type:'hardware',platform:'desktop',from:1984,to:1994,retail:900,rate:.64,desc:'面向早期兼容机的扩展板卡。'},
    {id:'doscn',name:'DOS 汉字系统',category:'基础软件',type:'software',platform:'desktop',from:1984,to:1996,retail:260,rate:.45,desc:'为早期微机提供中文处理能力。'},
    {id:'arcade',name:'街机游戏',category:'电子游戏',type:'game',platform:'arcade',from:1984,to:1998,retail:680,rate:.55,desc:'面向街机厅的电子游戏内容。'},
    {id:'hk',name:'汉卡',category:'中文处理硬件',type:'hardware',platform:'desktop',from:1985,to:1995,retail:1200,rate:.55,desc:'在软字库成熟前提供中文显示能力。'},
    {id:'pager',name:'数字寻呼机',category:'通信终端',type:'hardware',platform:'terminal',from:1986,to:2002,retail:680,rate:.62,desc:'移动通信普及前的个人信息终端。'},
    {id:'training',name:'数据库培训软件',category:'教育软件',type:'software',platform:'desktop',from:1986,to:1997,retail:420,rate:.46,desc:'数据库学习与企业培训内容。'},
    {id:'fax',name:'传真调制一体机',category:'通信设备',type:'hardware',platform:'terminal',from:1987,to:2003,retail:3200,rate:.62,desc:'办公传真与数据通信设备。'},
    {id:'edu8',name:'8 位学习机',category:'教育电子',type:'game',platform:'terminal',from:1987,to:1999,retail:680,rate:.58,desc:'家庭计算与学习娱乐终端。'},
    {id:'console8',name:'8 位电视游戏机',category:'游戏主机',type:'game',platform:'terminal',from:1988,to:2001,retail:520,rate:.55,desc:'面向家庭电视的游戏硬件与内容。'},
    {id:'dict',name:'电子词典',category:'教育电子',type:'hardware',platform:'terminal',from:1989,to:2009,retail:480,rate:.58,desc:'便携词典与学习工具。'},
    {id:'word',name:'中文文字处理软件',category:'办公软件',type:'software',platform:'desktop',from:1989,to:2006,retail:300,rate:.50,desc:'中文编辑、排版与打印。'},
    {id:'console16',name:'16 位电视游戏机',category:'游戏主机',type:'game',platform:'terminal',from:1991,to:2002,retail:960,rate:.58,desc:'更强画面与声音的家庭游戏设备。'},
    {id:'antivirus',name:'杀毒软件',category:'安全软件',type:'software',platform:'desktop',from:1991,to:2013,retail:400,rate:.50,desc:'保护个人电脑与企业终端。'},
    {id:'pos',name:'财务进销存软件',category:'企业软件',type:'software',platform:'desktop',from:1992,to:2011,retail:1600,rate:.48,desc:'管理采购、库存、销售与财务。'},
    {id:'multi',name:'多媒体电脑',category:'个人电脑',type:'hardware',platform:'desktop',from:1993,to:2007,retail:12000,rate:.60,desc:'集成图像、声音与光盘能力。'},
    {id:'sound',name:'声卡音箱套装',category:'电脑配件',type:'hardware',platform:'desktop',from:1993,to:2004,retail:680,rate:.60,desc:'为个人电脑提供多媒体音频。'},
    {id:'router',name:'局域网路由器',category:'网络设备',type:'hardware',platform:'terminal',from:1994,to:2014,retail:2400,rate:.63,desc:'连接企业局域网与外部网络。'},
    {id:'cdr',name:'光驱套件',category:'电脑配件',type:'hardware',platform:'desktop',from:1994,to:2005,retail:900,rate:.60,desc:'读取软件、游戏与多媒体光盘。'},
    {id:'cdgame',name:'光盘游戏',category:'电子游戏',type:'game',platform:'desktop',from:1994,to:2005,retail:98,rate:.44,desc:'面向个人电脑的光盘游戏。'},
    {id:'modem',name:'拨号调制解调器',category:'网络设备',type:'hardware',platform:'terminal',from:1995,to:2006,retail:760,rate:.60,desc:'通过电话线接入互联网。'},
    {id:'pcgame',name:'国产单机游戏',category:'电子游戏',type:'game',platform:'desktop',from:1995,to:2008,retail:68,rate:.45,desc:'面向中文用户的单机游戏。'},
    {id:'server',name:'企业服务器',category:'企业设备',type:'hardware',platform:'terminal',from:1996,to:2015,retail:18000,rate:.63,desc:'承载网站、数据库与企业应用。'},
    {id:'erp',name:'企业管理软件',category:'企业软件',type:'software',platform:'desktop',from:1998,to:2017,retail:6800,rate:.48,desc:'整合企业资源与业务流程。'},
    {id:'handheld',name:'掌上游戏机',category:'游戏主机',type:'game',platform:'terminal',from:1998,to:2013,retail:980,rate:.60,desc:'便携式电子游戏终端。'},
    {id:'uflash',name:'U 盘',category:'存储设备',type:'hardware',platform:'desktop',from:2000,to:2015,retail:220,rate:.55,desc:'基于闪存的便携存储设备。'},
    {id:'laptop',name:'笔记本电脑',category:'个人电脑',type:'hardware',platform:'desktop',from:2000,to:null,retail:9000,rate:.64,desc:'兼顾移动办公与个人计算。'},
    {id:'portal',name:'门户建站套件',category:'互联网软件',type:'software',platform:'web',from:2000,to:2011,retail:1200,rate:.45,desc:'快速建设门户与内容网站。'},
    {id:'online',name:'网络游戏',category:'电子游戏',type:'game',platform:'web',from:2001,to:null,retail:60,rate:.42,desc:'持续运营的多人在线游戏。'},
    {id:'cybercafe',name:'网吧计费系统',category:'行业软件',type:'software',platform:'web',from:2001,to:2013,retail:1200,rate:.44,desc:'管理上机、计费与会员。'},
    {id:'adsl',name:'ADSL 路由器',category:'网络设备',type:'hardware',platform:'terminal',from:2001,to:2014,retail:520,rate:.58,desc:'面向家庭与小企业的宽带接入。'},
    {id:'mp3',name:'MP3 播放器',category:'消费电子',type:'hardware',platform:'terminal',from:2002,to:2012,retail:760,rate:.58,desc:'便携数字音乐播放器。'},
    {id:'ecom',name:'电商运营系统',category:'互联网软件',type:'software',platform:'web',from:2003,to:null,retail:3600,rate:.46,desc:'管理商品、订单、支付与会员。'},
    {id:'mp4',name:'MP4 播放器',category:'消费电子',type:'hardware',platform:'terminal',from:2005,to:2013,retail:980,rate:.58,desc:'兼顾音乐与视频的便携终端。'},
    {id:'searchad',name:'搜索广告系统',category:'互联网软件',type:'software',platform:'web',from:2005,to:2019,retail:3000,rate:.40,desc:'匹配搜索需求与商业推广。'},
    {id:'forum',name:'社区论坛系统',category:'互联网软件',type:'software',platform:'web',from:2005,to:2016,retail:1800,rate:.42,desc:'建设用户社区与讨论平台。'},
    {id:'phone',name:'多点触控智能手机',category:'移动终端',type:'hardware',platform:'mobile',from:2007,to:2023,retail:3200,rate:.63,desc:'融合通信、媒体与互联网能力。'},
    {id:'netbook',name:'上网本',category:'个人电脑',type:'hardware',platform:'desktop',from:2008,to:2014,retail:2600,rate:.60,desc:'轻量、低价的移动互联网电脑。'},
    {id:'mobilegame',name:'手机游戏',category:'电子游戏',type:'game',platform:'mobile',from:2008,to:null,retail:18,rate:.36,desc:'面向移动终端的游戏内容。'},
    {id:'mobile',name:'3G 智能终端',category:'移动终端',type:'hardware',platform:'mobile',from:2009,to:2016,retail:3490,rate:.60,desc:'面向中国 3G 网络的智能设备。'},
    {id:'g3',name:'3G 上网卡',category:'网络设备',type:'hardware',platform:'mobile',from:2009,to:2016,retail:380,rate:.57,desc:'让电脑接入 3G 移动网络。'},
    {id:'android',name:'移动操作系统定制方案',category:'移动软件',type:'software',platform:'mobile',from:2010,to:2020,retail:4200,rate:.42,desc:'面向手机厂商的系统与应用方案。'},
    {id:'cloud',name:'云服务订阅',category:'云服务',type:'software',platform:'cloud',from:2010,to:null,retail:980,rate:.38,desc:'按需提供存储与计算服务。'},
    {id:'tablet',name:'平板电脑',category:'移动终端',type:'hardware',platform:'mobile',from:2010,to:null,retail:2800,rate:.62,desc:'大屏触控移动计算设备。'},
    {id:'g4router',name:'4G 随身路由器',category:'网络设备',type:'hardware',platform:'mobile',from:2013,to:2022,retail:480,rate:.56,desc:'将 4G 网络共享给多台设备。'},
    {id:'payqr',name:'移动支付终端',category:'金融科技',type:'hardware',platform:'mobile',from:2013,to:null,retail:180,rate:.50,desc:'支持二维码收款与交易管理。'},
    {id:'saas',name:'SaaS 协同办公',category:'云服务',type:'software',platform:'cloud',from:2014,to:null,retail:680,rate:.36,desc:'浏览器与移动端协同办公。'},
    {id:'console',name:'新一代游戏主机',category:'游戏主机',type:'game',platform:'terminal',from:2014,to:2024,retail:2600,rate:.60,desc:'面向家庭娱乐的高清游戏平台。'},
    {id:'drone',name:'航拍无人机',category:'智能硬件',type:'hardware',platform:'terminal',from:2015,to:null,retail:4200,rate:.62,desc:'融合飞控、影像与无线通信。'},
    {id:'wear',name:'智能穿戴设备',category:'智能硬件',type:'hardware',platform:'mobile',from:2015,to:null,retail:1200,rate:.58,desc:'健康、通知与轻量交互终端。'},
    {id:'esportpc',name:'电竞整机',category:'个人电脑',type:'hardware',platform:'desktop',from:2016,to:null,retail:7600,rate:.62,desc:'面向高帧率游戏与赛事。'},
    {id:'vrgame',name:'VR 体验游戏',category:'电子游戏',type:'game',platform:'desktop',from:2016,to:null,retail:128,rate:.40,desc:'面向头显的沉浸式互动内容。'},
    {id:'vrgear',name:'VR 头显设备',category:'智能硬件',type:'hardware',platform:'terminal',from:2016,to:2024,retail:2800,rate:.62,desc:'提供空间追踪与沉浸显示。'},
    {id:'miniprog',name:'小程序商业服务',category:'移动软件',type:'software',platform:'mobile',from:2017,to:null,retail:1200,rate:.36,desc:'无需独立安装的轻量业务应用。'},
    {id:'speaker',name:'智能音箱',category:'智能硬件',type:'hardware',platform:'terminal',from:2017,to:null,retail:699,rate:.56,desc:'语音交互与家庭内容入口。'},
    {id:'live',name:'直播电商工具',category:'互联网软件',type:'software',platform:'cloud',from:2018,to:null,retail:880,rate:.34,desc:'管理直播、商品与转化数据。'},
    {id:'iot',name:'IoT 通信模组',category:'物联网',type:'hardware',platform:'terminal',from:2018,to:null,retail:120,rate:.52,desc:'为设备提供联网与远程管理能力。'},
    {id:'g5cpe',name:'5G CPE 终端',category:'网络设备',type:'hardware',platform:'mobile',from:2019,to:null,retail:1600,rate:.58,desc:'将 5G 网络转为本地宽带接入。'},
    {id:'aichip',name:'AI 推理设备',category:'智能计算',type:'hardware',platform:'terminal',from:2020,to:null,retail:6800,rate:.60,desc:'在本地执行视觉与语音模型。'},
    {id:'cloudgame',name:'云游戏服务',category:'电子游戏',type:'game',platform:'cloud',from:2020,to:null,retail:60,rate:.34,desc:'在云端渲染并串流游戏内容。'},
    {id:'codeai',name:'AI 编程助手',category:'开发工具',type:'software',platform:'cloud',from:2021,to:null,retail:1980,rate:.34,desc:'使用生成模型辅助编写与理解代码。'},
    {id:'genai',name:'对话式生成 AI 应用',category:'生成式 AI',type:'software',platform:'cloud',from:2022,to:null,retail:1680,rate:.35,desc:'通过自然语言生成、总结与推理。'},
    {id:'handpc',name:'掌上游戏电脑',category:'游戏主机',type:'game',platform:'desktop',from:2022,to:null,retail:3999,rate:.61,desc:'便携运行个人电脑游戏。'},
    {id:'aiphone',name:'AI 影像手机',category:'移动终端',type:'hardware',platform:'mobile',from:2023,to:null,retail:4500,rate:.61,desc:'端侧大模型驱动的计算摄影与智能助手。'},
    {id:'console2',name:'次世代游戏主机',category:'游戏主机',type:'game',platform:'terminal',from:2024,to:null,retail:3200,rate:.60,desc:'高帧率光线追踪与数字版为主的家庭游戏平台。'},
    {id:'aipc',name:'AI PC 整机',category:'智能计算',type:'hardware',platform:'desktop',from:2024,to:null,retail:6800,rate:.61,desc:'集成 NPU 的端侧 AI 个人电脑。'},
    {id:'wifi7',name:'Wi-Fi 7 路由器',category:'网络设备',type:'hardware',platform:'terminal',from:2024,to:null,retail:999,rate:.56,desc:'面向新一代高吞吐低时延无线网络。'},
    {id:'spatial',name:'空间计算头显',category:'智能硬件',type:'hardware',platform:'terminal',from:2024,to:null,retail:2999,rate:.60,desc:'融合空间追踪、显示与交互。'},
    {id:'agentos',name:'AI 智能体平台',category:'生成式 AI',type:'software',platform:'cloud',from:2025,to:null,retail:2600,rate:.34,desc:'让模型调用工具并完成多步骤任务。'},
    {id:'robotkit',name:'具身智能开发套件',category:'机器人',type:'hardware',platform:'terminal',from:2025,to:null,retail:9800,rate:.62,desc:'整合传感、控制与 AI 推理。'},
    // 代理库断档补全：追加在末尾以保持既有产品的供应商分配稳定；可用性完全由 from/to 决定。
    {id:'dtp',name:'桌面出版排版系统',category:'办公软件',type:'software',platform:'desktop',from:1990,to:2004,retail:1800,rate:.46,desc:'面向报刊、宣传册与商务文档的图文排版。'},
    {id:'ups',name:'UPS 不间断电源',category:'电脑周边',type:'hardware',platform:'terminal',from:1990,to:null,retail:1250,rate:.60,desc:'为微机、服务器与网络设备提供断电保护。'},
    {id:'dvd',name:'DVD 播放机',category:'影音设备',type:'hardware',platform:'terminal',from:1997,to:2009,retail:1500,rate:.60,desc:'面向家庭与商业展示的数字光盘影音设备。'},
    {id:'mail',name:'企业邮件系统',category:'企业软件',type:'software',platform:'web',from:1997,to:2012,retail:2800,rate:.44,desc:'提供企业邮箱、通讯录与内部消息协作。'},
    {id:'usb',name:'USB 接口扩展卡',category:'电脑配件',type:'hardware',platform:'desktop',from:1999,to:2010,retail:360,rate:.56,desc:'为早期兼容机补充 USB 外设连接能力。'},
    {id:'pda',name:'PDA 掌上电脑',category:'移动终端',type:'hardware',platform:'mobile',from:1999,to:2012,retail:2200,rate:.61,desc:'用于日程、通讯录与移动办公的掌中终端。'},
    {id:'blog',name:'博客发布系统',category:'互联网软件',type:'software',platform:'web',from:2004,to:2014,retail:1600,rate:.42,desc:'建设内容发布、评论与订阅驱动的博客站点。'},
    {id:'dcamera',name:'便携式数码相机',category:'数码影像',type:'hardware',platform:'mobile',from:2004,to:2016,retail:2400,rate:.60,desc:'面向家庭、门店与内容制作的数字影像设备。'},
    {id:'gps',name:'GPS 车载导航仪',category:'车载电子',type:'hardware',platform:'mobile',from:2006,to:2017,retail:1800,rate:.60,desc:'提供离线地图、路线规划与车载语音导航。'},
    {id:'videoconf',name:'网络视频会议系统',category:'企业软件',type:'software',platform:'web',from:2006,to:2020,retail:4200,rate:.44,desc:'支持异地语音、视频与文档协同会议。'},
    {id:'mobiledev',name:'移动应用开发工具',category:'开发工具',type:'software',platform:'mobile',from:2011,to:2022,retail:3800,rate:.42,desc:'用于移动应用构建、调试与版本发布。'},
    {id:'tvbox',name:'智能电视盒子',category:'家庭影音',type:'hardware',platform:'terminal',from:2012,to:2024,retail:699,rate:.57,desc:'把网络视频与应用服务接入家庭电视。'}
  ];
  var supplierNames={hardware:['华星电子','长城机电','智联设备'],software:['晨光软件','远东数码','中科云联'],game:['银河互动','新星娱乐','启航游戏']};
  // from 是代理目录开放年份，to 是停止新签与供货的年份；to 当年清售，次年退出目录。
  // 品牌产品按公开首发年份校准；1979 年首发的 Walkman 等早于游戏起点的产品从 1984 年起可代理。
  // 早期进口须经有经营权的外贸渠道；真实品牌只用于标识历史产品，不代表授予玩家官方代理权。
  var overseasOffers={
    importedAudio:{name:'进口便携录音设备',type:'消费电子',supplier:'外贸公司（委托进口）',country:'日本',from:1984,to:1996,fee:12000,cost:330,price:620,stability:82,desc:'早期便携磁带与录音设备，通过外贸渠道进口。'},
    ibmPcAt:{name:'IBM PC-AT',type:'个人电脑',supplier:'合规进口渠道（模拟）',country:'美国',from:1984,to:1989,fee:34000,cost:5800,price:9200,stability:88,desc:'1984 年发布的 286 个人电脑，面向办公与专业计算。'},
    sonyWalkman:{name:'Sony Walkman 随身听',type:'消费电子',supplier:'合规进口渠道（模拟）',country:'日本',from:1984,to:2000,fee:15000,cost:360,price:680,stability:91,desc:'1979 年首发的便携磁带播放器；游戏开局时已上市。'},
    ibmThinkPad:{name:'IBM ThinkPad 笔记本',type:'个人电脑',supplier:'合规进口渠道（模拟）',country:'美国',from:1992,to:2005,fee:45000,cost:7300,price:11800,stability:87,desc:'1992 年发布的商务笔记本系列，面向移动办公。'},
    sonyPlayStation:{name:'Sony PlayStation 游戏机',type:'游戏主机',supplier:'合规进口渠道（模拟）',country:'日本',from:1994,to:2001,fee:30000,cost:1580,price:2600,stability:86,desc:'1994 年发布的初代光盘游戏主机。'},
    windows95:{name:'Microsoft Windows 95',type:'办公软件',supplier:'合规进口渠道（模拟）',country:'美国',from:1995,to:2001,fee:20000,cost:310,price:580,stability:90,desc:'1995 年发布的桌面操作系统，2001 年结束支持。'},
    appleIphone:{name:'Apple iPhone 智能手机',type:'移动终端',supplier:'合规进口渠道（模拟）',country:'美国',from:2007,to:null,fee:78000,cost:3200,price:5200,stability:84,desc:'2007 年发布的多点触控智能手机，融合通信与互联网服务。'}
  };
  var typeLabels={hardware:'硬件产品',software:'软件与服务',game:'游戏产品'};
  function product(id){return products.find(function(x){return x.id===id})||null}
  function isAvailable(item,year){var y=Number(year)||1984;return !!item&&y>=item.from&&(!item.to||y<item.to)}
  function availableProducts(year){return products.filter(function(x){return isAvailable(x,year)})}
  function researchOptions(year){return availableProducts(year).sort(function(a,b){return b.from-a.from||a.name.localeCompare(b.name,'zh-CN')})}
  function currentTechnology(year){var y=Number(year)||1984;return technologies.reduce(function(result,item){return item.year<=y?item:result},technologies[0])}
  function nextTechnology(year){var y=Number(year)||1984;return technologies.find(function(item){return item.year>y})||null}
  // 单个门店与渠道可触达的客户基数随年代扩张（城镇化、居民购买力与渠道渗透率）。
  // 校准依据：商品零售价相对职工工资持续下降（1984 年一台兼容机约合 5.2 年人均工资，
  // 2020 年代同类产品不足 0.15 年），若销量容量固定不变，代理与自研路线的收入永远
  // 追不上同步上涨的人力成本。系数由长期经营诊断（43 年 / 23 条策略）校准。
  // 2026-09-29 末期体验修复（方案 A，endgame 审查验证）：末段锚点上抬。
  // 原 [2015,2.28],[2020,2.52],[2026,2.68] 与 priceIndex(5.97) 的比值从 2000 年起 26 年恒为 0.44，
  // 末期 10 年 CAGR 仅 1.6%，纯守成无增长感。上抬后 2020s CAGR 2.4%→3.3%，
  // 43 年全路线护栏实测 14/24 存活、领先 8.54×（<9 护栏）、goal chain 全过；2010 前不动，中期斜率影响 ≤3.5%。
  var marketScaleAnchors=[[1984,1],[1990,1.12],[1995,1.28],[2000,1.48],[2005,1.72],[2010,2],[2015,2.36],[2020,2.90],[2026,3.20]];
  function marketScale(year){var y=Math.max(1984,Math.min(2026,Number(year)||1984));for(var i=1;i<marketScaleAnchors.length;i++){if(y<=marketScaleAnchors[i][0]){var a=marketScaleAnchors[i-1],b=marketScaleAnchors[i];return a[1]+(b[1]-a[1])*(y-a[0])/(b[0]-a[0])}}return marketScaleAnchors[marketScaleAnchors.length-1][1]}
  // 2026-12-02 代理现金流调优：降低签约门槛（最低 ¥5,000、系数降 ~40%）并给予直供拿货折扣（毛利率抬升约 +9~10pp），
  // 让开局与中前期代理路线能形成正向周转，同时保留「代理稳健走量、自研高利爆发」的阶梯定位。
  function marketOffers(){var result=products.reduce(function(result,item,index){var suppliers=supplierNames[item.type],directDiscount=item.type==='software'?.05:.06,rate=Math.max(.36,Math.min(.72,item.rate-directDiscount)),cost=Math.max(1,Math.round(item.retail*rate)),fee=Math.max(5000,Math.round(item.retail*(item.type==='software'?4:7)/1000)*1000);result[item.id]={name:item.name,type:item.category,supplier:suppliers[index%suppliers.length],from:item.from,to:item.to,fee:fee,cost:cost,price:item.retail,stability:82+(index%9),historyId:item.id,desc:item.desc};return result},{});return Object.assign(result,overseasOffers)}
  function npcProduct(year,npcId,seed,strategy,reference){var type=npcId==='chenxiao'?'software':npcId==='xinghe'||npcId==='beichen'?'hardware':null,pool=availableProducts(year).filter(function(x){return strategy==='platform'?x.type==='game':!type||x.type===type});if(reference&&strategy!=='platform'){var same=pool.filter(function(x){return x.category===reference.category});if(!same.length&&reference.productType){var type=reference.productType==='game-pc'||reference.productType==='game-gameconsole'?'game':reference.productType==='hardware-pc'?'hardware':reference.productType;same=pool.filter(function(x){return x.type===type&&(reference.productType!=='hardware-game'||x.category==='游戏主机')})}if(same.length)pool=same}if(!pool.length)return null;pool.sort(function(a,b){return b.from-a.from});var recent=pool.filter(function(x){return x.from>=Number(year)-4});pool=recent.length?recent:pool;var item=pool[Math.abs(Number(seed)||0)%pool.length],brands={xinghe:'星河',chenxiao:'晨光',yuandong:'远东',beichen:'北辰',huaxin:'华新'};return {id:item.id,name:(brands[npcId]||'新锐')+item.name,category:item.category,type:item.type,platform:item.platform,from:item.from}}
  window.HistoryGame={technologies:technologies,products:products,typeLabels:typeLabels,product:product,isAvailable:isAvailable,availableProducts:availableProducts,researchOptions:researchOptions,currentTechnology:currentTechnology,nextTechnology:nextTechnology,marketOffers:marketOffers,npcProduct:npcProduct,marketScale:marketScale};
})();
