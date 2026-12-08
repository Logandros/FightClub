local _, ns = ...

ns.notableData = {}

-- Static notable NPC catalog (public game npcIDs / mapIDs / enemy pets).
-- Enemy pets are battlepet:species:level:rarity:health:power:speed strings.

local HEADERS = {
	{ id = 2248, name = "Isle of Dorn", expansion = 10 },
	{ id = 2214, name = "The Ringing Deeps", expansion = 10 },
	{ id = 2215, name = "Hallowfall", expansion = 10 },
	{ id = 2255, name = "Azj-Kahet", expansion = 10 },
	{ id = 2022, name = "The Waking Shores", expansion = 9 },
	{ id = 2023, name = "Ohn'ahran Plains", expansion = 9 },
	{ id = 2024, name = "The Azure Span", expansion = 9 },
	{ id = 2025, name = "Thaldraszus", expansion = 9 },
	{ id = 2151, name = "The Forbidden Reach", expansion = 9 },
	{ id = 2133, name = "Zaralek Cavern", expansion = 9 },
	{ id = 1565, name = "Ardenweald", expansion = 8 },
	{ id = 1533, name = "Bastion", expansion = 8 },
	{ id = 1536, name = "Maldraxxus", expansion = 8 },
	{ id = 1525, name = "Revendreth", expansion = 8 },
	{ id = 1578, name = "Blackrock Depths", expansion = 7 },
	{ id = 1505, name = "Stratholme", expansion = 7 },
	{ id = 842, name = "Gnomeregan", expansion = 7 },
	{ id = 1462, name = "Mechagon Island", expansion = 7 },
	{ id = 1355, name = "Nazjatar", expansion = 7 },
	{ id = 876, name = "Kul Tiras", expansion = 7 },
	{ id = 875, name = "Zandalar", expansion = 7 },
	{ id = 836, name = "The Deadmines", expansion = 6 },
	{ id = 825, name = "Wailing Caverns", expansion = 6 },
	{ id = 905, name = "Argus", expansion = 6 },
	{ id = 646, name = "Broken Shore", expansion = 6 },
	{ id = 630, name = "Azsuna", expansion = 6 },
	{ id = 627, name = "Dalaran", expansion = 6 },
	{ id = 650, name = "Highmountain", expansion = 6 },
	{ id = 634, name = "Stormheim", expansion = 6 },
	{ id = 680, name = "Suramar", expansion = 6 },
	{ id = 641, name = "Val'sharah", expansion = 6 },
	{ id = 572, name = "Draenor", expansion = 5 },
	-- Synthetic header IDs (not mapIDs): Rematch groups these as named sections.
	{ id = 58201, name = "Menagerie", expansion = 5 },
	{ id = 58202, name = "Garrison", expansion = 5 },
	{ id = 534, name = "Tanaan Jungle", expansion = 5 },
	{ id = 571, name = "Timeless Isle", expansion = 4 },
	{ id = 424, name = "Pandaria", expansion = 8 },
	{ id = 276, name = "The Maelstrom", expansion = 3 },
	{ id = 113, name = "Northrend", expansion = 6 },
	{ id = 101, name = "Outland", expansion = 1 },
	{ id = 407, name = "Darkmoon Island", expansion = 0 },
	{ id = 12, name = "Kalimdor", expansion = 7 },
	{ id = 13, name = "Eastern Kingdoms", expansion = 6 },
}

local TARGETS = {
	{ headerID = 2248, npcID = 223446, mapID = 2248, name = "Collector Dyna", pets = { "battlepet:4551:25:4:1587:297:297", "battlepet:4550:25:3:1481:276:276", "battlepet:4549:25:3:1481:374:276" } },
	{ headerID = 2248, npcID = 223407, mapID = 2248, name = "Awakened Custodian", pets = { "battlepet:4561:25:5:2426:300:338" } },
	{ headerID = 2214, npcID = 223444, mapID = 2214, name = "Friendhaver Grem", pets = { "battlepet:4564:25:4:1587:297:297", "battlepet:4553:25:4:1587:297:297", "battlepet:4554:25:3:1481:276:276" } },
	{ headerID = 2214, npcID = 222535, mapID = 2214, name = "Haywire Servobot", pets = { "battlepet:4488:25:5:2020:342:244" } },
	{ headerID = 2215, npcID = 223442, mapID = 2215, name = "Kyrie", pets = { "battlepet:4559:25:3:1481:276:276", "battlepet:4555:25:4:1587:297:297", "battlepet:4552:25:3:1481:276:276" } },
	{ headerID = 2215, npcID = 223409, mapID = 2215, name = "Guttergunk", pets = { "battlepet:4562:25:5:2504:285:319" } },
	{ headerID = 2255, npcID = 223406, mapID = 2255, name = "Zaedu", pets = { "battlepet:4560:25:5:2036:330:338" } },
	{ headerID = 2022, npcID = 196264, mapID = 2022, name = "Haniko", pets = { "battlepet:3387:25:2:1225:285:255", "battlepet:3386:25:3:1684:317:195", "battlepet:3388:25:4:2112:332:385" } },
	{ headerID = 2022, npcID = 189376, mapID = 2022, name = "Swog", pets = { "battlepet:3268:25:5:4183:315:300" } },
	{ headerID = 2022, npcID = 201802, mapID = 2022, name = "Excavator Morgrum Emberflint", pets = { "battlepet:3452:25:4:2095:346:306", "battlepet:3451:25:4:1675:420:280", "battlepet:3450:25:4:1850:367:332" } },
	{ headerID = 2022, npcID = 201849, mapID = 2022, name = "Adinakon", pets = { "battlepet:3453:25:5:1645:255:300" } },
	{ headerID = 2023, npcID = 197102, mapID = 2023, name = "Bakhushek", pets = { "battlepet:3392:25:4:1587:297:227", "battlepet:3391:25:4:2112:297:297" } },
	{ headerID = 2023, npcID = 197447, mapID = 2023, name = "Stormamu", pets = { "battlepet:3402:25:5:1801:285:338" } },
	{ headerID = 2023, npcID = 201878, mapID = 2023, name = "Vikshi Thunderpaw", pets = { "battlepet:3457:25:4:1412:364:346", "battlepet:3456:25:4:1675:367:315", "battlepet:3455:25:4:1500:381:346" } },
	{ headerID = 2023, npcID = 201858, mapID = 2023, name = "Lyver", pets = { "battlepet:3454:25:5:1958:297:367" } },
	{ headerID = 2024, npcID = 197417, mapID = 2024, name = "Arcantus", pets = { "battlepet:3401:25:5:2192:285:263" } },
	{ headerID = 2024, npcID = 196069, mapID = 2024, name = "Patchu", pets = { "battlepet:3393:25:4:1631:297:262", "battlepet:3394:25:4:1412:297:262", "battlepet:3395:25:4:1062:329:311" } },
	{ headerID = 2024, npcID = 196206, mapID = 2024, name = "Gwosh" },
	{ headerID = 2024, npcID = 201899, mapID = 2024, name = "Izal Whitemoon", pets = { "battlepet:3460:25:4:1832:297:311", "battlepet:3459:25:4:1832:297:311", "battlepet:3458:25:4:1832:297:311" } },
	{ headerID = 2024, npcID = 202440, mapID = 2024, name = "Enok the Stinky", pets = { "battlepet:3465:25:5:1958:330:333" } },
	{ headerID = 2025, npcID = 197336, mapID = 2025, name = "Enyobon", pets = { "battlepet:3396:25:5:2036:315:300" } },
	{ headerID = 2025, npcID = 197350, mapID = 2025, name = "Setimothes", pets = { "battlepet:3397:25:0:1169:175:263", "battlepet:3398:25:2:1375:278:278", "battlepet:3400:25:3:1644:309:276" } },
	{ headerID = 2025, npcID = 202458, mapID = 2025, name = "Stargazer Zenoth", pets = { "battlepet:3474:25:5:1881:375:281", "battlepet:3473:25:5:1600:390:371", "battlepet:3472:25:5:1413:375:263" } },
	{ headerID = 2025, npcID = 202452, mapID = 2025, name = "Malfunctioning Matrix", pets = { "battlepet:3466:25:5:3051:285:300" } },
	{ headerID = 2151, npcID = 200677, mapID = 2151, name = "Storm-Touched Swoglet", pets = { "battlepet:3444:25:4:2489:224:280" } },
	{ headerID = 2151, npcID = 200684, mapID = 2151, name = "Vortex", pets = { "battlepet:3429:25:5:3207:315:394" } },
	{ headerID = 2151, npcID = 200682, mapID = 2151, name = "Vortex", pets = { "battlepet:3433:25:4:2270:259:324" } },
	{ headerID = 2151, npcID = 200685, mapID = 2151, name = "Vortex", pets = { "battlepet:3437:25:3:1843:234:292" } },
	{ headerID = 2151, npcID = 200679, mapID = 2151, name = "Storm-Touched Skitterer", pets = { "battlepet:3442:25:4:2416:266:245" } },
	{ headerID = 2151, npcID = 200688, mapID = 2151, name = "Wildfire", pets = { "battlepet:3431:25:5:3207:315:394" } },
	{ headerID = 2151, npcID = 200686, mapID = 2151, name = "Wildfire", pets = { "battlepet:3435:25:4:2489:273:341" } },
	{ headerID = 2151, npcID = 200689, mapID = 2151, name = "Wildfire", pets = { "battlepet:3439:25:3:1775:240:301" } },
	{ headerID = 2151, npcID = 200678, mapID = 2151, name = "Storm-Touched Slyvern", pets = { "battlepet:3443:25:4:2270:224:332" } },
	{ headerID = 2151, npcID = 200692, mapID = 2151, name = "Tremblor", pets = { "battlepet:3430:25:5:3988:255:281" } },
	{ headerID = 2151, npcID = 200690, mapID = 2151, name = "Tremblor", pets = { "battlepet:3434:25:4:3108:231:245" } },
	{ headerID = 2151, npcID = 200693, mapID = 2151, name = "Tremblor", pets = { "battlepet:3438:25:3:2317:208:211" } },
	{ headerID = 2151, npcID = 200680, mapID = 2151, name = "Storm-Touched Ohuna", pets = { "battlepet:3441:25:4:2051:266:332" } },
	{ headerID = 2151, npcID = 200696, mapID = 2151, name = "Flow", pets = { "battlepet:3432:25:5:3793:278:300" } },
	{ headerID = 2151, npcID = 200694, mapID = 2151, name = "Flow", pets = { "battlepet:3436:25:4:2944:241:271" } },
	{ headerID = 2151, npcID = 200697, mapID = 2151, name = "Flow", pets = { "battlepet:3440:25:3:2131:218:244" } },
	{ headerID = 2133, npcID = 204926, mapID = 2133, name = "Delver Mardei", pets = { "battlepet:3570:25:4:1587:402:297", "battlepet:3569:25:4:1587:402:297", "battlepet:3568:25:4:1675:350:350" } },
	{ headerID = 2133, npcID = 201004, mapID = 2133, name = "Explorer Bezzert", pets = { "battlepet:3560:25:3:1481:341:308", "battlepet:3559:25:3:1481:374:276", "battlepet:3558:25:4:1762:332:367" } },
	{ headerID = 2133, npcID = 204792, mapID = 2133, name = "Shinmura", pets = { "battlepet:3565:25:3:1725:374:308", "battlepet:3566:25:3:1969:325:276", "battlepet:3567:25:4:1762:350:332" } },
	{ headerID = 2133, npcID = 204934, mapID = 2133, name = "Trainer Orlogg", pets = { "battlepet:3572:25:3:1887:309:276", "battlepet:3571:25:5:1694:394:319", "battlepet:3573:25:4:2025:332:297" } },
	{ headerID = 1565, npcID = 175778, mapID = 1565, name = "Briarpaw", pets = { "battlepet:3070:25:5:2036:375:319" } },
	{ headerID = 1565, npcID = 175779, mapID = 1565, name = "Chittermaw", pets = { "battlepet:3071:25:5:2114:360:300" } },
	{ headerID = 1565, npcID = 173377, mapID = 1565, name = "Faryl", pets = { "battlepet:3003:25:3:1952:333:330", "battlepet:3004:25:3:1671:361:332", "battlepet:3005:25:3:2113:403:403" } },
	{ headerID = 1565, npcID = 173372, mapID = 1565, name = "Glitterdust", pets = { "battlepet:3000:25:3:1684:387:411", "battlepet:3001:25:3:2196:330:354", "battlepet:3002:25:3:1928:362:317" } },
	{ headerID = 1565, npcID = 175780, mapID = 1565, name = "Mistwing", pets = { "battlepet:3072:25:5:2426:345:319" } },
	{ headerID = 1565, npcID = 173376, mapID = 1565, name = "Nightfang", pets = { "battlepet:2998:25:3:2791:273:314" } },
	{ headerID = 1565, npcID = 173381, mapID = 1565, name = "Rascal", pets = { "battlepet:2999:25:3:2858:283:341" } },
	{ headerID = 1533, npcID = 175777, mapID = 1533, name = "Crystalsnap", pets = { "battlepet:3068:25:5:2192:330:225" } },
	{ headerID = 1533, npcID = 175783, mapID = 1533, name = "Digallo", pets = { "battlepet:3075:25:5:2348:360:338" } },
	{ headerID = 1533, npcID = 173133, mapID = 1533, name = "Jawbone", pets = { "battlepet:2968:25:3:2303:202:138" } },
	{ headerID = 1533, npcID = 175785, mapID = 1533, name = "Kostos", pets = { "battlepet:3077:25:5:2270:420:356" } },
	{ headerID = 1533, npcID = 173131, mapID = 1533, name = "Stratios", pets = { "battlepet:2972:25:3:1684:289:249", "battlepet:2973:25:3:1197:406:333", "battlepet:2974:25:3:1847:333:276" } },
	{ headerID = 1533, npcID = 173129, mapID = 1533, name = "Thenia", pets = { "battlepet:2969:25:3:1766:223:447", "battlepet:2970:25:3:1766:349:285", "battlepet:2971:25:3:2253:284:219" } },
	{ headerID = 1533, npcID = 173130, mapID = 1533, name = "Zolla", pets = { "battlepet:2975:25:3:2172:333:236", "battlepet:2976:25:3:1400:289:370", "battlepet:2977:25:3:2237:357:249" } },
	{ headerID = 1536, npcID = 173257, mapID = 1536, name = "Caregiver Maximillian", pets = { "battlepet:2980:25:3:1989:292:325", "battlepet:2981:25:3:2416:528:219", "battlepet:2982:25:3:1969:422:455" } },
	{ headerID = 1536, npcID = 173267, mapID = 1536, name = "Dundley Stickyfingers", pets = { "battlepet:2986:25:3:2034:357:249", "battlepet:2987:25:3:1806:357:439", "battlepet:2988:25:3:1583:341:309" } },
	{ headerID = 1536, npcID = 175784, mapID = 1536, name = "Gelatinous", pets = { "battlepet:3076:25:5:2504:435:263" } },
	{ headerID = 1536, npcID = 175786, mapID = 1536, name = "Glurp", pets = { "battlepet:3078:25:5:2582:405:281" } },
	{ headerID = 1536, npcID = 173274, mapID = 1536, name = "Gorgemouth", pets = { "battlepet:2978:25:3:3488:338:249" } },
	{ headerID = 1536, npcID = 173263, mapID = 1536, name = "Rotgut", pets = { "battlepet:2983:25:3:1729:317:318", "battlepet:2984:25:3:2355:382:289", "battlepet:2985:25:3:1684:512:219" } },
	{ headerID = 1525, npcID = 173331, mapID = 1525, name = "Addius the Tormentor", pets = { "battlepet:2996:25:3:3025:325:219" } },
	{ headerID = 1525, npcID = 173324, mapID = 1525, name = "Eyegor", pets = { "battlepet:2992:25:3:1887:366:317", "battlepet:2993:25:3:2356:280:333", "battlepet:2994:25:3:2741:317:219" } },
	{ headerID = 1525, npcID = 173303, mapID = 1525, name = "Scorch", pets = { "battlepet:2979:25:3:2879:361:366" } },
	{ headerID = 1525, npcID = 175781, mapID = 1525, name = "Sewer Creeper", pets = { "battlepet:3073:25:5:2192:375:309" } },
	{ headerID = 1525, npcID = 173315, mapID = 1525, name = "Sylla", pets = { "battlepet:2989:25:3:1928:362:260", "battlepet:2990:25:3:1766:333:333", "battlepet:2991:25:3:1400:484:219" } },
	{ headerID = 1525, npcID = 175782, mapID = 1525, name = "The Countess", pets = { "battlepet:3074:25:5:2036:405:328" } },
	{ headerID = 1578, npcID = 160209, mapID = 1578, name = "Horu Cloudwatcher", pets = { "battlepet:2801:25:4:1391:350:280", "battlepet:2800:25:4:1566:324:284", "battlepet:2799:25:4:1500:324:280" } },
	{ headerID = 1578, npcID = 161650, mapID = 1578, name = "Liz", pets = { "battlepet:2816:25:4:1978:267:305" } },
	{ headerID = 1578, npcID = 161651, mapID = 1578, name = "Ralf", pets = { "battlepet:2817:25:4:1978:249:355" } },
	{ headerID = 1578, npcID = 161649, mapID = 1578, name = "Rampage", pets = { "battlepet:2815:25:4:2270:273:324" } },
	{ headerID = 1578, npcID = 160207, mapID = 1578, name = "Therin Skysong", pets = { "battlepet:2802:25:4:1850:311:333", "battlepet:2803:25:4:1806:289:311" } },
	{ headerID = 1578, npcID = 161662, mapID = 1578, name = "Char", pets = { "battlepet:2822:25:4:2197:287:324" } },
	{ headerID = 1578, npcID = 161663, mapID = 1578, name = "Tempton", pets = { "battlepet:2823:25:4:1978:320:305" } },
	{ headerID = 1578, npcID = 161661, mapID = 1578, name = "Wilbur", pets = { "battlepet:2821:25:4:2270:255:324" } },
	{ headerID = 1578, npcID = 161657, mapID = 1578, name = "Ninn Jah", pets = { "battlepet:2819:25:4:1978:291:355" } },
	{ headerID = 1578, npcID = 161658, mapID = 1578, name = "Shred", pets = { "battlepet:2820:25:4:2110:335:305" } },
	{ headerID = 1578, npcID = 161656, mapID = 1578, name = "Splint", pets = { "battlepet:2818:25:4:1978:224:394" } },
	{ headerID = 1578, npcID = 160206, mapID = 1578, name = "Alran Heartshade", pets = { "battlepet:2804:25:4:1500:236:376", "battlepet:2805:25:4:1916:219:254", "battlepet:2806:25:4:1767:250:302" } },
	{ headerID = 1578, npcID = 160208, mapID = 1578, name = "Zuna Skullcrush", pets = { "battlepet:2807:25:4:1723:268:245", "battlepet:2808:25:4:1631:350:236", "battlepet:2809:25:4:1723:297:192" } },
	{ headerID = 1578, npcID = 160210, mapID = 1578, name = "Tasha Riley", pets = { "battlepet:2810:25:4:1526:342:315", "battlepet:2811:25:4:2200:267:306", "battlepet:2812:25:4:1828:350:293" } },
	{ headerID = 1578, npcID = 160205, mapID = 1578, name = "Pixy Wizzle", pets = { "battlepet:2814:25:5:13319:403:206" } },
	{ headerID = 1505, npcID = 150923, mapID = 1505, name = "Belchling", pets = { "battlepet:2609:25:3:1268:143:260", "battlepet:2611:25:3:1403:305:203", "battlepet:2601:25:3:1200:175:260" } },
	{ headerID = 1505, npcID = 150922, mapID = 1505, name = "Sludge Belcher", pets = { "battlepet:2608:25:4:2634:259:192" } },
	{ headerID = 1505, npcID = 150914, mapID = 1505, name = "Wandering Phantasm", pets = { "battlepet:2600:25:3:1288:244:334", "battlepet:2606:25:3:1288:264:301", "battlepet:2601:25:3:1200:175:260" } },
	{ headerID = 1505, npcID = 150911, mapID = 1505, name = "Crypt Fiend", pets = { "battlepet:2597:25:3:1335:244:370", "battlepet:2611:25:3:1403:305:203", "battlepet:2598:25:3:1268:240:301" } },
	{ headerID = 1505, npcID = 150925, mapID = 1505, name = "Liz the Tormentor", pets = { "battlepet:2612:25:4:1869:224:319" } },
	{ headerID = 1505, npcID = 155145, mapID = 1505, name = "Plagued Critters", pets = { "battlepet:2595:25:0:1041:226:188", "battlepet:2594:25:0:1006:250:219", "battlepet:2593:25:0:1350:156:200" } },
	{ headerID = 1505, npcID = 155267, mapID = 1505, name = "Risen Guard", pets = { "battlepet:2751:25:3:1322:251:297", "battlepet:2611:25:3:1403:305:203", "battlepet:2598:25:3:1268:240:301" } },
	{ headerID = 1505, npcID = 150929, mapID = 1505, name = "Nefarious Terry", pets = { "battlepet:2613:25:4:2161:301:302" } },
	{ headerID = 1505, npcID = 150918, mapID = 1505, name = "Tommy the Cruel", pets = { "battlepet:2603:25:3:1403:253:406" } },
	{ headerID = 1505, npcID = 150917, mapID = 1505, name = "Huncher", pets = { "battlepet:2602:25:3:1505:325:260" } },
	{ headerID = 1505, npcID = 150858, mapID = 1505, name = "Blackmane", pets = { "battlepet:2592:25:4:1322:273:254" } },
	{ headerID = 1505, npcID = 155414, mapID = 1505, name = "Ezra Grimm", pets = { "battlepet:2768:25:4:1102:315:245", "battlepet:2769:25:4:1176:250:236", "battlepet:2770:25:4:1789:259:241" } },
	{ headerID = 1505, npcID = 155413, mapID = 1505, name = "Postmaster Malown", pets = { "battlepet:2774:25:4:1500:311:276", "battlepet:2771:25:4:1570:307:311", "battlepet:2772:25:4:2226:215:255" } },
	{ headerID = 842, npcID = 146001, mapID = 840, name = "Prototype Annoy-O-Tron", pets = { "battlepet:2501:25:4:2634:252:280" } },
	{ headerID = 842, npcID = 146182, mapID = 841, name = "Living Sludge", pets = { "battlepet:2503:25:3:1406:231:289", "battlepet:2486:25:3:1775:195:260", "battlepet:2486:25:3:1775:195:260" } },
	{ headerID = 842, npcID = 146183, mapID = 841, name = "Living Napalm", pets = { "battlepet:2502:25:3:1403:292:260", "battlepet:2500:25:3:1166:208:406", "battlepet:2496:25:3:1322:264:273" } },
	{ headerID = 842, npcID = 146181, mapID = 841, name = "Living Permafrost", pets = { "battlepet:2504:25:3:1945:208:227", "battlepet:2485:25:3:1335:241:301", "battlepet:2496:25:3:1322:264:273" } },
	{ headerID = 842, npcID = 146932, mapID = 841, name = "Door Control Console", pets = { "battlepet:2497:25:4:1062:350:324", "battlepet:2498:25:4:1150:297:254", "battlepet:2499:25:4:1150:297:262" } },
	{ headerID = 842, npcID = 145971, mapID = 842, name = "Cockroach", pets = { "battlepet:2486:25:3:1775:195:260", "battlepet:2496:25:3:1322:264:273", "battlepet:2486:25:3:1775:195:260" } },
	{ headerID = 842, npcID = 145968, mapID = 842, name = "Leper Rat", pets = { "battlepet:2485:25:3:1335:241:301", "battlepet:2490:25:3:2046:240:260", "battlepet:2500:25:3:1166:208:406" } },
	{ headerID = 842, npcID = 146005, mapID = 842, name = "Bloated Leper Rat", pets = { "battlepet:2495:25:4:3254:312:311" } },
	{ headerID = 842, npcID = 146004, mapID = 842, name = "Gnomeregan Guard Mechanostrider", pets = { "battlepet:2494:25:3:1457:218:346", "battlepet:2486:25:3:1775:195:260", "battlepet:2485:25:3:1335:241:301" } },
	{ headerID = 842, npcID = 146003, mapID = 842, name = "Gnomeregan Guard Tiger", pets = { "battlepet:2493:25:3:1525:218:314", "battlepet:2490:25:3:2046:240:260", "battlepet:2486:25:3:1775:195:260" } },
	{ headerID = 842, npcID = 146002, mapID = 842, name = "Gnomeregan Guard Wolf", pets = { "battlepet:2492:25:3:1166:238:330", "battlepet:2487:25:3:1220:228:330", "battlepet:2496:25:3:1322:264:273" } },
	{ headerID = 842, npcID = 145988, mapID = 842, name = "Pulverizer Bot Mk 6001", pets = { "battlepet:2488:25:4:1308:200:294" } },
	{ headerID = 1462, npcID = 154926, mapID = 1462, name = "CK-9 Micro-Oppression Unit", pets = { "battlepet:2739:25:5:1879:420:300" } },
	{ headerID = 1462, npcID = 154925, mapID = 1462, name = "Creakclank", pets = { "battlepet:2738:25:5:1879:420:309" } },
	{ headerID = 1462, npcID = 154922, mapID = 1462, name = "Gnomefeaster", pets = { "battlepet:2735:25:5:1723:405:319" } },
	{ headerID = 1462, npcID = 154924, mapID = 1462, name = "Goldenbot XD", pets = { "battlepet:2737:25:5:1879:405:291" } },
	{ headerID = 1462, npcID = 154923, mapID = 1462, name = "Sputtertube", pets = { "battlepet:2736:25:5:1840:420:244" } },
	{ headerID = 1462, npcID = 154928, mapID = 1462, name = "Unit 6", pets = { "battlepet:2741:25:5:1723:435:253" } },
	{ headerID = 1462, npcID = 154929, mapID = 1462, name = "Unit 17", pets = { "battlepet:2742:25:5:1723:435:225" } },
	{ headerID = 1462, npcID = 154927, mapID = 1462, name = "Unit 35", pets = { "battlepet:2740:25:5:1801:420:234" } },
	{ headerID = 1355, npcID = 154911, mapID = 1355, name = "Chomp", pets = { "battlepet:2724:25:5:1840:420:347" } },
	{ headerID = 1355, npcID = 154915, mapID = 1355, name = "Elderspawn of Nalaada", pets = { "battlepet:2728:25:5:1723:420:356" } },
	{ headerID = 1355, npcID = 154920, mapID = 1355, name = "Frenzied Knifefang", pets = { "battlepet:2733:25:5:1801:435:263" } },
	{ headerID = 1355, npcID = 154921, mapID = 1355, name = "Giant Opaline Conch", pets = { "battlepet:2734:25:5:1840:435:366" } },
	{ headerID = 1355, npcID = 154918, mapID = 1355, name = "Kelpstone", pets = { "battlepet:2731:25:5:1958:420:375" } },
	{ headerID = 1355, npcID = 154917, mapID = 1355, name = "Mindshackle", pets = { "battlepet:2730:25:5:1879:420:323" } },
	{ headerID = 1355, npcID = 154914, mapID = 1355, name = "Pearlhusk Crawler", pets = { "battlepet:2727:25:5:1879:405:356" } },
	{ headerID = 1355, npcID = 154910, mapID = 1355, name = "Prince Wiggletail", pets = { "battlepet:2723:25:5:1684:330:338" } },
	{ headerID = 1355, npcID = 154916, mapID = 1355, name = "Ravenous Scalespawn", pets = { "battlepet:2729:25:5:1879:435:319" } },
	{ headerID = 1355, npcID = 154913, mapID = 1355, name = "Shadowspike Lurker", pets = { "battlepet:2726:25:5:1801:390:272" } },
	{ headerID = 1355, npcID = 154912, mapID = 1355, name = "Silence", pets = { "battlepet:2725:25:5:1723:420:281" } },
	{ headerID = 1355, npcID = 154919, mapID = 1355, name = "Voltgorger", pets = { "battlepet:2732:25:5:1840:405:342" } },
	{ headerID = 876, npcID = 139489, mapID = 896, name = "Captain Hermes", pets = { "battlepet:2193:25:3:1587:289:252", "battlepet:2194:25:3:1380:333:256", "battlepet:2195:25:3:1546:256:293" } },
	{ headerID = 876, npcID = 140461, mapID = 896, name = "Dilbert McClint", pets = { "battlepet:2209:25:3:1400:260:325", "battlepet:2206:25:3:1400:289:289", "battlepet:2208:25:3:1684:276:268" } },
	{ headerID = 876, npcID = 140813, mapID = 896, name = "Fizzie Sparkwhistle", pets = { "battlepet:2210:25:3:1465:289:273", "battlepet:2211:25:3:2131:260:260", "battlepet:2212:25:3:2131:260:260" } },
	{ headerID = 876, npcID = 140880, mapID = 896, name = "Michael Skarn", pets = { "battlepet:2213:25:3:5462:260:325", "battlepet:2214:25:3:5462:260:325", "battlepet:2215:25:3:5462:260:325" } },
	{ headerID = 876, npcID = 139987, mapID = 942, name = "Bristlespine", pets = { "battlepet:2200:25:4:2999:189:236" } },
	{ headerID = 876, npcID = 140315, mapID = 942, name = "Eddie Fixit", pets = { "battlepet:2205:25:3:2765:249:219", "battlepet:2203:25:3:2765:249:219", "battlepet:2204:25:3:2765:249:219" } },
	{ headerID = 876, npcID = 141002, mapID = 942, name = "Ellie Vern", pets = { "battlepet:2220:25:3:1668:273:330", "battlepet:2221:25:3:1603:366:179", "battlepet:2222:25:3:1684:317:317" } },
	{ headerID = 876, npcID = 141046, mapID = 942, name = "Leana Darkwind", pets = { "battlepet:2223:25:3:1546:330:301", "battlepet:2225:25:3:1546:330:301", "battlepet:2226:25:3:1546:289:341" } },
	{ headerID = 876, npcID = 141479, mapID = 895, name = "Burly", pets = { "battlepet:2330:25:3:1709:249:292", "battlepet:2332:25:3:1546:322:292", "battlepet:2333:25:3:1969:260:260" } },
	{ headerID = 876, npcID = 141215, mapID = 895, name = "Chitara", pets = { "battlepet:2230:25:4:1177:294:367" } },
	{ headerID = 876, npcID = 141292, mapID = 895, name = "Delia Hanako", pets = { "battlepet:2233:25:3:1709:338:236", "battlepet:2232:25:3:1546:284:322", "battlepet:2231:25:3:1562:289:322" } },
	{ headerID = 876, npcID = 141077, mapID = 895, name = "Kwint", pets = { "battlepet:2229:25:3:1952:370:260", "battlepet:2228:25:3:1952:289:341", "battlepet:2227:25:3:1952:370:260" } },
	{ headerID = 875, npcID = 141879, mapID = 864, name = "Keeyo", pets = { "battlepet:2345:25:3:1522:289:330", "battlepet:2346:25:3:1542:317:276", "battlepet:2347:25:3:1725:272:301" } },
	{ headerID = 875, npcID = 142054, mapID = 864, name = "Kusa", pets = { "battlepet:2359:25:3:1749:273:285", "battlepet:2357:25:3:1542:288:288", "battlepet:2358:25:3:1542:288:288" } },
	{ headerID = 875, npcID = 141945, mapID = 864, name = "Sizzik", pets = { "battlepet:2355:25:3:1400:97:406", "battlepet:2354:25:3:2050:260:260", "battlepet:2353:25:3:1709:322:260" } },
	{ headerID = 875, npcID = 141969, mapID = 864, name = "Spineleaf", pets = { "battlepet:2356:25:3:2574:231:285" } },
	{ headerID = 875, npcID = 141588, mapID = 863, name = "Bloodtusk", pets = { "battlepet:2337:25:3:2642:218:273" } },
	{ headerID = 875, npcID = 141799, mapID = 863, name = "Grady Prett", pets = { "battlepet:2338:25:3:1400:330:330", "battlepet:2339:25:3:1400:330:330", "battlepet:2340:25:3:1400:330:330" } },
	{ headerID = 875, npcID = 141814, mapID = 863, name = "Korval Darkbeard", pets = { "battlepet:2341:25:3:1831:260:330", "battlepet:2343:25:3:1400:349:301", "battlepet:2344:25:3:1668:260:330" } },
	{ headerID = 875, npcID = 141529, mapID = 863, name = "Lozu", pets = { "battlepet:2334:25:3:1546:260:338", "battlepet:2335:25:3:1400:314:313", "battlepet:2336:25:3:1400:374:260" } },
	{ headerID = 875, npcID = 142151, mapID = 862, name = "Jammer", pets = { "battlepet:2367:25:3:2980:218:273" } },
	{ headerID = 875, npcID = 142096, mapID = 862, name = "Karaga", pets = { "battlepet:2360:25:3:1749:297:285", "battlepet:2361:25:3:1668:260:313", "battlepet:2363:25:3:1481:260:357" } },
	{ headerID = 875, npcID = 142114, mapID = 862, name = "Talia Sparkbrow", pets = { "battlepet:2364:25:3:1400:284:337", "battlepet:2365:25:3:1526:314:285", "battlepet:2366:25:3:2131:260:260" } },
	{ headerID = 875, npcID = 142234, mapID = 862, name = "Zujai", pets = { "battlepet:2368:25:3:1546:273:330", "battlepet:2370:25:3:1607:330:260", "battlepet:2371:25:3:1400:284:349" } },
	{ headerID = 836, npcID = 119409, mapID = 836, name = "Foe Reaper 50", pets = { "battlepet:2031:25:4:1745:319:280" } },
	{ headerID = 836, npcID = 119346, mapID = 836, name = "Unfortunate Defias", pets = { "battlepet:2023:25:2:1258:226:240", "battlepet:2038:25:1:1000:207:259", "battlepet:2039:25:1:1160:185:245" } },
	{ headerID = 836, npcID = 119342, mapID = 836, name = "Angry Geode", pets = { "battlepet:2027:25:2:1320:192:267", "battlepet:2038:25:1:1000:207:259", "battlepet:2040:25:1:1160:196:234" } },
	{ headerID = 836, npcID = 119341, mapID = 836, name = "Mining Monkey", pets = { "battlepet:2028:25:3:1302:231:289", "battlepet:2039:25:1:1160:185:245", "battlepet:2038:25:1:1000:207:259" } },
	{ headerID = 836, npcID = 119408, mapID = 836, name = "\\", pets = { "battlepet:2033:25:4:1745:305:250" } },
	{ headerID = 836, npcID = 119343, mapID = 836, name = "Klutz's Battle Rat", pets = { "battlepet:2026:25:2:1208:240:240", "battlepet:2039:25:1:1160:185:245", "battlepet:2039:25:1:1160:185:245" } },
	{ headerID = 836, npcID = 119345, mapID = 836, name = "Klutz's Battle Monkey", pets = { "battlepet:2024:25:2:1208:214:267", "battlepet:2038:25:1:1000:207:259", "battlepet:2038:25:1:1000:207:259" } },
	{ headerID = 836, npcID = 119344, mapID = 836, name = "Klutz's Battle Bird", pets = { "battlepet:2025:25:2:1145:214:282", "battlepet:2039:25:1:1160:185:245", "battlepet:2040:25:1:1160:196:234" } },
	{ headerID = 836, npcID = 119407, mapID = 836, name = "Cookie's Leftovers", pets = { "battlepet:2032:25:5:2036:278:300" } },
	{ headerID = 825, npcID = 116786, mapID = 825, name = "Deviate Smallclaw", pets = { "battlepet:1989:25:1:1000:220:220", "battlepet:1989:25:1:1000:220:220", "battlepet:1988:25:1:1103:196:220" } },
	{ headerID = 825, npcID = 116788, mapID = 825, name = "Deviate Chomper", pets = { "battlepet:1988:25:1:1103:196:220", "battlepet:1988:25:1:1103:196:220", "battlepet:1988:25:1:1103:196:220" } },
	{ headerID = 825, npcID = 116787, mapID = 825, name = "Deviate Flapper", pets = { "battlepet:1987:25:1:1045:196:231", "battlepet:1989:25:1:1000:220:220", "battlepet:1987:25:1:1045:196:231" } },
	{ headerID = 825, npcID = 116789, mapID = 825, name = "Son of Skum", pets = { "battlepet:1990:25:4:1745:305:294", "battlepet:1987:25:1:1045:196:231", "battlepet:1989:25:1:1000:220:220" } },
	{ headerID = 825, npcID = 116792, mapID = 825, name = "Phyxia", pets = { "battlepet:1993:25:2:1258:226:267", "battlepet:1989:25:1:1000:220:220", "battlepet:1989:25:1:1000:220:220" } },
	{ headerID = 825, npcID = 116791, mapID = 825, name = "Dreadcoil", pets = { "battlepet:1992:25:2:1320:216:267", "battlepet:1988:25:1:1103:196:220", "battlepet:1989:25:1:1000:220:220" } },
	{ headerID = 825, npcID = 116790, mapID = 825, name = "Vilefang", pets = { "battlepet:1991:25:2:1208:216:300", "battlepet:1987:25:1:1045:196:231", "battlepet:1987:25:1:1045:196:231" } },
	{ headerID = 825, npcID = 116793, mapID = 825, name = "Hiss", pets = { "battlepet:1994:25:4:1614:319:311", "battlepet:1988:25:1:1103:196:220", "battlepet:1987:25:1:1045:196:231" } },
	{ headerID = 825, npcID = 116794, mapID = 825, name = "Growing Ectoplasm", pets = { "battlepet:1995:25:3:1437:260:276", "battlepet:1987:25:1:1045:196:231", "battlepet:1988:25:1:1103:196:220" } },
	{ headerID = 825, npcID = 116795, mapID = 825, name = "Budding Everliving Spore", pets = { "battlepet:1996:25:5:2231:353:300", "battlepet:1987:25:1:1045:196:231", "battlepet:1988:25:1:1103:196:220" } },
	{ headerID = 905, npcID = 128020, mapID = 885, name = "Bloat", pets = { "battlepet:2108:25:5:1879:540:291" } },
	{ headerID = 905, npcID = 128021, mapID = 885, name = "Earseeker", pets = { "battlepet:2109:25:5:1958:525:309" } },
	{ headerID = 905, npcID = 128023, mapID = 885, name = "Minixis", pets = { "battlepet:2111:25:5:2192:555:225" } },
	{ headerID = 905, npcID = 128024, mapID = 885, name = "One-of-Many", pets = { "battlepet:2110:25:5:2114:495:281" } },
	{ headerID = 905, npcID = 128022, mapID = 885, name = "Pilfer", pets = { "battlepet:2112:25:5:2153:488:263" } },
	{ headerID = 905, npcID = 128019, mapID = 885, name = "Watcher", pets = { "battlepet:2107:25:5:1801:555:413" } },
	{ headerID = 905, npcID = 128009, mapID = 830, name = "Baneglow", pets = { "battlepet:2097:25:5:1997:518:309" } },
	{ headerID = 905, npcID = 128011, mapID = 830, name = "Deathscreech", pets = { "battlepet:2099:25:5:2075:503:356" } },
	{ headerID = 905, npcID = 128008, mapID = 830, name = "Foulclaw", pets = { "battlepet:2096:25:5:1840:548:384" } },
	{ headerID = 905, npcID = 128012, mapID = 830, name = "Gnasher", pets = { "battlepet:2100:25:5:1997:518:328" } },
	{ headerID = 905, npcID = 128010, mapID = 830, name = "Retch", pets = { "battlepet:2098:25:5:2114:495:319" } },
	{ headerID = 905, npcID = 128007, mapID = 830, name = "Ruinhoof", pets = { "battlepet:2095:25:5:1919:533:384" } },
	{ headerID = 905, npcID = 128013, mapID = 882, name = "Bucky", pets = { "battlepet:2101:25:5:1958:525:338" } },
	{ headerID = 905, npcID = 128017, mapID = 882, name = "Corrupted Blood of Argus", pets = { "battlepet:2105:25:5:1919:533:291" } },
	{ headerID = 905, npcID = 128015, mapID = 882, name = "Gloamwing", pets = { "battlepet:2103:25:5:2036:510:300" } },
	{ headerID = 905, npcID = 128018, mapID = 882, name = "Mar'cuus", pets = { "battlepet:2106:25:5:2075:503:347" } },
	{ headerID = 905, npcID = 128016, mapID = 882, name = "Shadeflicker", pets = { "battlepet:2104:25:5:2036:510:328" } },
	{ headerID = 905, npcID = 128014, mapID = 882, name = "Snozz", pets = { "battlepet:2102:25:5:1879:540:375" } },
	{ headerID = 646, npcID = 117950, mapID = 646, name = "Madam Viciosa", pets = { "battlepet:2011:25:4:1456:280:359", "battlepet:2012:25:4:1570:311:294", "battlepet:2013:25:4:1587:297:297" } },
	{ headerID = 646, npcID = 117951, mapID = 646, name = "Nameless Mystic", pets = { "battlepet:2008:25:4:1614:303:294", "battlepet:2009:25:4:1500:350:280", "battlepet:2010:25:4:1745:311:262" } },
	{ headerID = 646, npcID = 117934, mapID = 646, name = "Sissix", pets = { "battlepet:2014:25:4:1657:294:294", "battlepet:2015:25:4:1657:311:280", "battlepet:2016:25:4:1657:311:280" } },
	{ headerID = 630, npcID = 98489, mapID = 630, name = "Shipwrecked Captive", pets = { "battlepet:1781:25:4:1570:315:294", "battlepet:1782:25:4:1657:320:271", "battlepet:1780:25:4:1657:276:315" } },
	{ headerID = 630, npcID = 106476, mapID = 630, name = "Beguiling Orb", pets = { "battlepet:1893:25:3:1481:276:276", "battlepet:1894:25:3:1481:276:276", "battlepet:1892:25:3:1481:276:276" } },
	{ headerID = 630, npcID = 105898, mapID = 630, name = "Blottis", pets = { "battlepet:1883:25:4:2999:270:240" } },
	{ headerID = 630, npcID = 97323, mapID = 630, name = "Felspider", pets = { "battlepet:1731:25:0:854:178:235", "battlepet:647:25:0:916:178:223", "battlepet:706:25:0:916:178:223" } },
	{ headerID = 630, npcID = 106552, mapID = 630, name = "Nightwatcher Merayl", pets = { "battlepet:1897:25:3:1465:289:273", "battlepet:1898:25:3:1806:276:227", "battlepet:1899:25:3:1400:325:260" } },
	{ headerID = 630, npcID = 106417, mapID = 630, name = "Vinu", pets = { "battlepet:1891:25:4:2343:350:280", "battlepet:478:25:2:1258:192:252", "battlepet:1583:25:2:1020:264:225" } },
	{ headerID = 630, npcID = 106542, mapID = 630, name = "Wounded Azurewing Whelpling", pets = { "battlepet:1895:25:4:2007:355:294", "battlepet:1896:25:4:2095:324:311" } },
	{ headerID = 627, npcID = 107489, mapID = 627, name = "Amalia", pets = { "battlepet:1905:25:3:1725:260:260", "battlepet:1904:25:3:1400:260:325", "battlepet:1906:25:3:1400:325:260" } },
	{ headerID = 627, npcID = 99210, mapID = 627, name = "Bodhi Sunwayver", pets = { "battlepet:1800:25:3:1627:289:244", "battlepet:1801:25:3:1481:244:325", "battlepet:1799:25:3:1481:276:276" } },
	{ headerID = 627, npcID = 99742, mapID = 627, name = "Heliosus", pets = { "battlepet:1815:25:5:2176:305:315" } },
	{ headerID = 627, npcID = 99182, mapID = 627, name = "Sir Galveston", pets = { "battlepet:1795:25:4:1552:308:304", "battlepet:1796:25:4:1500:329:294", "battlepet:1797:25:4:1570:329:276" } },
	{ headerID = 627, npcID = 105241, mapID = 627, name = "Splint Jr.", pets = { "battlepet:1855:25:5:1883:440:329" } },
	{ headerID = 627, npcID = 105840, mapID = 627, name = "Stitches Jr. Jr.", pets = { "battlepet:1880:25:4:3873:308:227" } },
	{ headerID = 627, npcID = 97804, mapID = 627, name = "Tiffany Nelson", pets = { "battlepet:1748:25:4:1482:297:329", "battlepet:1746:25:4:1762:262:315", "battlepet:1745:25:4:1482:276:346" } },
	{ headerID = 650, npcID = 99077, mapID = 650, name = "Bredda Tenderhide", pets = { "battlepet:1790:25:4:1587:332:280", "battlepet:1791:25:4:1657:280:374", "battlepet:1792:25:4:1614:320:276" } },
	{ headerID = 650, npcID = 99150, mapID = 650, name = "Grixis Tinypop", pets = { "battlepet:1798:25:4:1745:262:311", "battlepet:1793:25:4:1587:297:297", "battlepet:1794:25:4:1587:367:245" } },
	{ headerID = 650, npcID = 104782, mapID = 650, name = "Hungry Icefang", pets = { "battlepet:1843:25:4:1796:249:311", "battlepet:1441:25:0:1062:158:210", "battlepet:391:25:0:968:150:238" } },
	{ headerID = 650, npcID = 105841, mapID = 650, name = "Lil'idan", pets = { "battlepet:1881:25:4:2416:342:267" } },
	{ headerID = 650, npcID = 104553, mapID = 659, name = "Odrogg", pets = { "battlepet:1842:25:3:1790:289:208", "battlepet:1841:25:3:1790:305:195", "battlepet:1840:25:3:1790:289:208" } },
	{ headerID = 650, npcID = 98572, mapID = 656, name = "Rocko", pets = { "battlepet:1811:25:5:1645:240:300" } },
	{ headerID = 634, npcID = 105842, mapID = 634, name = "Chromadon", pets = { "battlepet:1882:25:4:2999:259:245" } },
	{ headerID = 634, npcID = 105512, mapID = 634, name = "Envoy of the Hunt", pets = { "battlepet:1871:25:5:2069:319:263", "battlepet:1872:25:5:2069:319:263" } },
	{ headerID = 634, npcID = 99878, mapID = 634, name = "Ominitron Defense System", pets = { "battlepet:1816:25:4:1587:297:210", "battlepet:1817:25:4:1587:297:210", "battlepet:1818:25:4:1587:297:210" } },
	-- Same fight as 99878; Rematch aliases the golem click unit to the console.
	{ headerID = 634, npcID = 99880, mapID = 634, name = "Ominitron Defense System", pets = { "battlepet:1816:25:4:1587:297:210", "battlepet:1817:25:4:1587:297:210", "battlepet:1818:25:4:1587:297:210" } },
	{ headerID = 634, npcID = 98270, mapID = 634, name = "Robert Craig", pets = { "battlepet:1770:25:4:1762:315:245", "battlepet:1772:25:4:1657:311:280", "battlepet:1771:25:4:1570:280:329" } },
	{ headerID = 634, npcID = 105387, mapID = 634, name = "Andurs", pets = { "battlepet:1867:25:4:1850:280:280" } },
	{ headerID = 634, npcID = 105386, mapID = 634, name = "Rydyr", pets = { "battlepet:1866:25:4:1500:350:280" } },
	{ headerID = 634, npcID = 105455, mapID = 634, name = "Trapper Jarrun", pets = { "battlepet:1868:25:3:1627:260:289", "battlepet:1869:25:3:1546:297:252", "battlepet:1870:25:3:1465:289:273" } },
	{ headerID = 680, npcID = 97709, mapID = 680, name = "Master Tamer Flummox", pets = { "battlepet:1742:25:5:2163:413:272" } },
	{ headerID = 680, npcID = 105352, mapID = 680, name = "Surging Mana Crystal", pets = { "battlepet:1863:25:3:1339:272:325", "battlepet:1864:25:3:1664:272:260", "battlepet:1865:25:3:1339:337:260" } },
	{ headerID = 680, npcID = 105323, mapID = 680, name = "Ancient Catacomb Eggs", pets = { "battlepet:1860:25:4:1745:311:329", "battlepet:1861:25:3:1546:305:244", "battlepet:1862:25:3:1644:260:276" } },
	{ headerID = 680, npcID = 105250, mapID = 680, name = "Aulier", pets = { "battlepet:1857:25:4:1587:297:297", "battlepet:1858:25:4:1570:303:303", "battlepet:1859:25:4:1587:297:297" } },
	{ headerID = 680, npcID = 105674, mapID = 680, name = "Varenne", pets = { "battlepet:1873:25:3:1546:289:289", "battlepet:1874:25:3:1481:305:289", "battlepet:1875:25:3:1627:289:276" } },
	{ headerID = 680, npcID = 105779, mapID = 680, name = "Felsoul Seer", pets = { "battlepet:1877:25:4:1745:294:280", "battlepet:1878:25:4:1657:294:294", "battlepet:1879:25:4:1587:294:311" } },
	{ headerID = 641, npcID = 99035, mapID = 641, name = "Durian Strongfruit", pets = { "battlepet:1789:25:3:1709:257:257", "battlepet:1787:25:3:1522:276:268", "battlepet:1788:25:3:1562:260:276" } },
	{ headerID = 641, npcID = 105093, mapID = 641, name = "Fragment of Fire", pets = { "battlepet:1851:25:3:1319:305:289", "battlepet:1852:25:3:1465:289:273", "battlepet:1853:25:3:1831:265:227" } },
	{ headerID = 641, npcID = 97511, mapID = 641, name = "Shimmering Aquafly", pets = { "battlepet:1734:25:1:1045:174:259", "battlepet:393:25:2:1195:178:282", "battlepet:1583:25:2:1270:216:225" } },
	{ headerID = 641, npcID = 104992, mapID = 641, name = "The Maw", pets = { "battlepet:1849:25:5:1864:305:300" } },
	{ headerID = 641, npcID = 105009, mapID = 641, name = "Thistleleaf Bully", pets = { "battlepet:1850:25:4:1745:224:311", "battlepet:479:25:1:1057:154:275", "battlepet:393:25:0:1062:158:213" } },
	{ headerID = 641, npcID = 104970, mapID = 641, name = "Xorvasc", pets = { "battlepet:1847:25:3:1359:260:333", "battlepet:1846:25:3:1400:289:289", "battlepet:1848:25:3:1481:276:276" } },
	-- Menagerie (Lunarfall / Garrison pet menagerie)
	{ headerID = 58201, npcID = 85622, mapID = 582, name = "Challenge Post", pets = { "battlepet:1479:25:3:2395:260:309", "battlepet:1482:25:3:2497:276:244" } },
	{ headerID = 58201, npcID = 85517, mapID = 582, name = "Challenge Post", pets = { "battlepet:1483:25:3:1156:341:276", "battlepet:1484:25:3:1481:276:276", "battlepet:1485:25:3:1481:276:276" } },
	{ headerID = 58201, npcID = 85659, mapID = 582, name = "The Beakinator", pets = { "battlepet:1486:25:3:3264:221:195" } },
	{ headerID = 58201, npcID = 85624, mapID = 582, name = "Challenge Post", pets = { "battlepet:1488:25:3:2781:276:260", "battlepet:1487:25:3:2781:284:252" } },
	{ headerID = 58201, npcID = 85625, mapID = 582, name = "Challenge Post", pets = { "battlepet:1489:25:3:2700:317:236", "battlepet:1490:25:3:2497:317:276" } },
	{ headerID = 58201, npcID = 85626, mapID = 582, name = "Challenge Post", pets = { "battlepet:1492:25:3:1644:276:244", "battlepet:1494:25:3:1481:276:276", "battlepet:1493:25:3:1481:276:276" } },
	{ headerID = 58201, npcID = 85627, mapID = 582, name = "Challenge Post", pets = { "battlepet:1496:25:3:1481:276:276", "battlepet:1497:25:3:1420:284:280", "battlepet:1498:25:3:1400:309:260" } },
	{ headerID = 58201, npcID = 79751, mapID = 582, name = "Eleanor", pets = { "battlepet:1409:25:3:3264:221:219" } },
	{ headerID = 58201, npcID = 85629, mapID = 582, name = "Challenge Post", pets = { "battlepet:1500:25:3:2375:260:292", "battlepet:1499:25:3:2375:309:244" } },
	{ headerID = 58201, npcID = 85630, mapID = 582, name = "Challenge Post", pets = { "battlepet:1501:25:3:1806:244:244", "battlepet:1502:25:3:1481:276:260", "battlepet:1503:25:3:1562:292:244" } },
	{ headerID = 58201, npcID = 85650, mapID = 582, name = "Quintessence of Light", pets = { "battlepet:1480:25:3:4000:276:256" } },
	{ headerID = 58201, npcID = 85632, mapID = 582, name = "Challenge Post", pets = { "battlepet:1504:25:3:1359:252:317", "battlepet:1505:25:3:1359:301:276", "battlepet:1506:25:3:1359:301:276" } },
	{ headerID = 58201, npcID = 85685, mapID = 582, name = "Stitches Jr.", pets = { "battlepet:1507:25:3:3264:273:211" } },
	{ headerID = 58201, npcID = 85634, mapID = 582, name = "Challenge Post", pets = { "battlepet:1508:25:3:1562:260:276", "battlepet:1509:25:3:1481:301:236", "battlepet:1510:25:3:1562:292:244" } },
	{ headerID = 58201, npcID = 79179, mapID = 582, name = "Squirt", pets = { "battlepet:1400:25:3:1237:309:292", "battlepet:1401:25:3:1319:309:276", "battlepet:1402:25:3:1481:252:301" } },
	-- Garrison (Alliance Erris / Horde Kura / courtyard pets; include Frostwall NPC IDs)
	{ headerID = 58202, npcID = 91016, mapID = 582, name = "Erris the Collector", pets = { "battlepet:1648:23:3:1356:266:251", "battlepet:1651:23:2:1397:218:232", "battlepet:1649:23:3:1520:269:209" } },
	{ headerID = 58202, npcID = 90675, mapID = 582, name = "Erris the Collector", pets = { "battlepet:1640:23:3:1580:224:251", "battlepet:1641:23:2:1273:235:235", "battlepet:1642:23:3:1431:266:239" } },
	{ headerID = 58202, npcID = 91017, mapID = 582, name = "Erris the Collector", pets = { "battlepet:1654:23:3:1240:262:281", "battlepet:1653:23:3:1240:262:281", "battlepet:1652:23:0:977:202:216" } },
	{ headerID = 58202, npcID = 91014, mapID = 582, name = "Erris the Collector", pets = { "battlepet:1637:25:2:1273:235:235", "battlepet:1643:25:3:1356:266:251", "battlepet:1644:25:3:1431:266:239" } },
	{ headerID = 58202, npcID = 91015, mapID = 582, name = "Erris the Collector", pets = { "battlepet:1646:25:2:1204:221:276", "battlepet:1645:25:2:1328:207:259", "battlepet:1647:25:3:1221:311:236" } },
	{ headerID = 58202, npcID = 91363, mapID = 590, name = "Kura Thunderhoof", pets = { "battlepet:1648:23:3:1356:266:251", "battlepet:1651:23:2:1397:218:232", "battlepet:1649:23:3:1520:269:209" } },
	{ headerID = 58202, npcID = 91026, mapID = 590, name = "Kura Thunderhoof", pets = { "battlepet:1640:23:3:1580:224:251", "battlepet:1641:23:2:1273:235:235", "battlepet:1642:23:3:1431:266:239" } },
	{ headerID = 58202, npcID = 91364, mapID = 590, name = "Kura Thunderhoof", pets = { "battlepet:1654:23:3:1240:262:281", "battlepet:1653:23:3:1240:262:281", "battlepet:1652:23:0:977:202:216" } },
	{ headerID = 58202, npcID = 91361, mapID = 590, name = "Kura Thunderhoof", pets = { "battlepet:1637:25:2:1273:235:235", "battlepet:1643:25:3:1356:266:251", "battlepet:1644:25:3:1431:266:239" } },
	{ headerID = 58202, npcID = 91362, mapID = 590, name = "Kura Thunderhoof", pets = { "battlepet:1646:25:2:1204:221:276", "battlepet:1645:25:2:1328:207:259", "battlepet:1647:25:3:1221:311:236" } },
	{ headerID = 58202, npcID = 85420, mapID = 582, name = "Carrotus Maximus", pets = { "battlepet:1473:25:3:1335:221:252" } },
	{ headerID = 58202, npcID = 89131, mapID = 582, name = "Gnawface", pets = { "battlepet:1472:25:3:1166:221:292" } },
	{ headerID = 58202, npcID = 89130, mapID = 582, name = "Gorefu", pets = { "battlepet:1474:25:3:1318:221:256" } },
	{ headerID = 58202, npcID = 85419, mapID = 590, name = "Gnawface", pets = { "battlepet:1472:25:3:1166:221:292" } },
	{ headerID = 58202, npcID = 85463, mapID = 590, name = "Gorefu", pets = { "battlepet:1474:25:3:1318:221:256" } },
	{ headerID = 572, npcID = 87124, mapID = 539, name = "Ashlei", pets = { "battlepet:1547:25:3:1481:276:276", "battlepet:1548:25:3:1969:260:211", "battlepet:1549:25:3:1359:317:260" } },
	{ headerID = 572, npcID = 83837, mapID = 543, name = "Cymre Brightblade", pets = { "battlepet:1443:25:5:1769:315:287", "battlepet:1444:25:5:1694:319:300", "battlepet:1424:25:5:1675:315:315" } },
	{ headerID = 572, npcID = 87122, mapID = 525, name = "Gargra", pets = { "battlepet:1550:25:3:1400:325:260", "battlepet:1552:25:3:1400:260:325", "battlepet:1553:25:3:1546:289:260" } },
	{ headerID = 572, npcID = 87125, mapID = 535, name = "Taralune", pets = { "battlepet:1560:25:3:1546:379:260", "battlepet:1561:25:3:1546:338:260", "battlepet:1562:25:3:1546:354:260" } },
	{ headerID = 572, npcID = 87110, mapID = 550, name = "Tarr the Terrible", pets = { "battlepet:1555:25:3:1546:289:260", "battlepet:1554:25:3:1546:289:260", "battlepet:1556:25:3:1928:301:179" } },
	{ headerID = 572, npcID = 87123, mapID = 542, name = "Vesharr", pets = { "battlepet:1558:25:3:1546:289:260", "battlepet:1559:25:3:1546:289:260", "battlepet:1557:25:3:1400:325:260" } },
	{ headerID = 534, npcID = 94645, mapID = 534, name = "Bleakclaw", pets = { "battlepet:1681:25:5:1801:255:413", "battlepet:1468:25:2:1148:208:256", "battlepet:1586:25:1:1103:176:245" } },
	{ headerID = 534, npcID = 94638, mapID = 534, name = "Chaos Pup", pets = { "battlepet:1674:25:5:1411:368:366", "battlepet:417:25:0:916:150:263", "battlepet:1591:25:0:1010:158:223" } },
	{ headerID = 534, npcID = 94637, mapID = 534, name = "Corrupted Thundertail", pets = { "battlepet:1673:25:5:1801:330:319", "battlepet:417:25:0:958:158:235", "battlepet:1581:25:3:1369:234:244" } },
	{ headerID = 534, npcID = 94639, mapID = 534, name = "Cursed Spirit", pets = { "battlepet:1675:25:5:1606:330:366", "battlepet:1581:25:3:1099:286:244", "battlepet:1468:25:3:1115:266:264" } },
	{ headerID = 534, npcID = 94644, mapID = 534, name = "Dark Gazer", pets = { "battlepet:1680:25:5:1997:255:366", "battlepet:1468:25:2:1148:220:244", "battlepet:1593:25:0:1010:150:235" } },
	{ headerID = 534, npcID = 94650, mapID = 534, name = "Defiled Earth", pets = { "battlepet:1686:25:5:2192:255:319", "battlepet:417:25:2:1145:192:270", "battlepet:1591:25:0:968:160:225" } },
	{ headerID = 534, npcID = 94642, mapID = 534, name = "Direflame", pets = { "battlepet:1678:25:5:1606:293:413", "battlepet:1581:25:3:1099:286:244", "battlepet:1591:25:1:1103:174:245" } },
	{ headerID = 534, npcID = 94647, mapID = 534, name = "Dreadwalker", pets = { "battlepet:1683:25:5:1411:405:319", "battlepet:417:25:0:968:160:225", "battlepet:1593:25:2:1145:192:270" } },
	{ headerID = 534, npcID = 94640, mapID = 534, name = "Felfly", pets = { "battlepet:1676:25:5:1606:255:459", "battlepet:450:25:1:1343:176:193", "battlepet:450:25:1:1343:176:193" } },
	{ headerID = 534, npcID = 94601, mapID = 534, name = "Felsworn Sentry", pets = { "battlepet:1671:25:5:1997:293:319", "battlepet:1586:25:1:1000:196:245", "battlepet:1468:25:0:877:205:203" } },
	{ headerID = 534, npcID = 94643, mapID = 534, name = "Mirecroak", pets = { "battlepet:1679:25:5:1411:330:413", "battlepet:483:25:0:1062:158:210", "battlepet:483:25:3:1302:208:276" } },
	{ headerID = 534, npcID = 94648, mapID = 534, name = "Netherfist", pets = { "battlepet:1684:25:5:1606:368:319", "battlepet:1586:25:2:1195:192:267", "battlepet:1468:25:0:919:183:213" } },
	{ headerID = 534, npcID = 94649, mapID = 534, name = "Skrillix", pets = { "battlepet:1685:25:5:1411:293:459", "battlepet:1581:25:3:1369:234:244", "battlepet:1581:25:3:1369:234:244" } },
	{ headerID = 534, npcID = 94641, mapID = 534, name = "Tainted Maulclaw", pets = { "battlepet:1677:25:5:1801:293:366", "battlepet:417:25:0:1010:150:235", "battlepet:1593:25:2:1145:192:270" } },
	{ headerID = 534, npcID = 94646, mapID = 534, name = "Vile Blood of Draenor", pets = { "battlepet:1682:25:5:1671:305:381", "battlepet:483:25:1:1160:174:231", "battlepet:1468:25:0:919:183:213" } },
	{ headerID = 571, npcID = 71927, mapID = 571, name = "Chen Stormstout", pets = { "battlepet:1282:25:5:1600:381:287", "battlepet:1281:25:5:1600:319:375", "battlepet:1280:25:5:2069:300:281" } },
	{ headerID = 571, npcID = 71931, mapID = 571, name = "Taran Zhu", pets = { "battlepet:1295:25:5:1694:347:281", "battlepet:1293:25:5:1694:300:319", "battlepet:1292:25:5:1769:334:253" } },
	{ headerID = 571, npcID = 71924, mapID = 571, name = "Wrathion", pets = { "battlepet:1299:25:5:1600:300:375", "battlepet:1301:25:5:1975:300:300", "battlepet:1300:25:5:1600:375:300" } },
	{ headerID = 571, npcID = 71933, mapID = 571, name = "Blingtron 4000", pets = { "battlepet:1278:25:5:1600:384:272", "battlepet:1279:25:5:2069:300:281", "battlepet:1277:25:5:1694:300:356" } },
	{ headerID = 571, npcID = 71930, mapID = 571, name = "Shademaster Kiryn", pets = { "battlepet:1288:25:5:2256:300:244", "battlepet:1287:25:5:1600:413:272", "battlepet:1286:25:5:1577:295:384" } },
	{ headerID = 571, npcID = 71932, mapID = 571, name = "Wise Mari", pets = { "battlepet:1296:25:5:2209:300:263", "battlepet:1298:25:5:1600:375:300", "battlepet:1297:25:5:1600:300:384" } },
	{ headerID = 571, npcID = 71934, mapID = 571, name = "Dr. Ion Goldbloom", pets = { "battlepet:1269:25:5:1600:422:253", "battlepet:1271:25:5:1694:300:338", "battlepet:1268:25:5:2163:314:248" } },
	{ headerID = 571, npcID = 71926, mapID = 571, name = "Lorewalker Cho", pets = { "battlepet:1285:25:5:1600:281:394", "battlepet:1284:25:5:2209:300:253", "battlepet:1283:25:5:1600:431:244" } },
	{ headerID = 571, npcID = 71929, mapID = 571, name = "Sully \\", pets = { "battlepet:1291:25:5:1975:319:263", "battlepet:1289:25:5:1600:431:263", "battlepet:1290:25:5:1741:319:309" } },
	{ headerID = 571, npcID = 72285, mapID = 571, name = "Chi-Chi, Hatchling of Chi-Ji", pets = { "battlepet:1311:25:5:1840:485:310" } },
	{ headerID = 571, npcID = 72009, mapID = 571, name = "Xu-Fu, Cub of Xuen", pets = { "battlepet:1267:25:5:1840:485:296" } },
	{ headerID = 571, npcID = 72291, mapID = 571, name = "Yu'la, Broodling of Yu'lon", pets = { "battlepet:1317:25:5:1840:485:287" } },
	{ headerID = 571, npcID = 72290, mapID = 571, name = "Zao, Calfling of Niuzao", pets = { "battlepet:1319:25:5:2153:458:276" } },
	{ headerID = 424, npcID = 176655, mapID = 379, name = "Anthea", pets = { "battlepet:3089:25:4:1500:280:350", "battlepet:3090:25:4:1850:280:280", "battlepet:3091:25:4:1500:350:280" } },
	{ headerID = 424, npcID = 162470, mapID = 1530, name = "Baruk Stone Defender", pets = { "battlepet:2860:25:5:2504:323:366" } },
	{ headerID = 424, npcID = 162468, mapID = 1530, name = "K'tiny the Mad", pets = { "battlepet:2858:25:5:2621:350:334" } },
	{ headerID = 424, npcID = 162469, mapID = 1530, name = "Tormentius", pets = { "battlepet:2859:25:5:2856:413:141" } },
	{ headerID = 424, npcID = 162471, mapID = 1530, name = "Vil'thik Hatchling", pets = { "battlepet:2861:25:5:3402:458:300" } },
	{ headerID = 424, npcID = 73626, mapID = 554, name = "Little Tommy Newcomer", pets = { "battlepet:1339:25:5:2631:750:206" } },
	{ headerID = 424, npcID = 68462, mapID = 422, name = "Flowing Pandaren Spirit", pets = { "battlepet:1132:25:5:1600:300:375", "battlepet:1133:25:5:1675:334:315", "battlepet:1138:25:5:1769:300:334" } },
	{ headerID = 424, npcID = 66739, mapID = 422, name = "Wastewalker Shu", pets = { "battlepet:1009:25:4:1657:311:280", "battlepet:1008:25:4:1850:280:280", "battlepet:1007:25:4:1500:350:280" } },
	{ headerID = 424, npcID = 66733, mapID = 418, name = "Mo'ruk", pets = { "battlepet:998:25:4:1657:280:311", "battlepet:1000:25:4:1500:311:311", "battlepet:999:25:4:1850:280:280" } },
	{ headerID = 424, npcID = 66738, mapID = 379, name = "Courageous Yon", pets = { "battlepet:1003:25:4:1657:280:311", "battlepet:1002:25:4:1657:280:311", "battlepet:1001:25:4:1500:311:311" } },
	{ headerID = 424, npcID = 68465, mapID = 379, name = "Thundering Pandaren Spirit", pets = { "battlepet:1141:25:5:1769:334:300", "battlepet:1134:25:5:1769:300:334", "battlepet:1137:25:5:1975:300:300" } },
	{ headerID = 424, npcID = 66730, mapID = 371, name = "Hyuna of the Shrines", pets = { "battlepet:994:25:4:1500:311:311", "battlepet:993:25:4:1500:280:350", "battlepet:992:25:4:1850:280:280" } },
	{ headerID = 424, npcID = 68464, mapID = 371, name = "Whispering Pandaren Spirit", pets = { "battlepet:1135:25:5:1769:315:315", "battlepet:1136:25:5:1694:319:319", "battlepet:1140:25:5:1694:319:319" } },
	{ headerID = 424, npcID = 68463, mapID = 388, name = "Burning Pandaren Spirit", pets = { "battlepet:1130:25:5:1600:334:334", "battlepet:1139:25:5:1600:334:334", "battlepet:1131:25:5:1675:315:334" } },
	{ headerID = 424, npcID = 66918, mapID = 388, name = "Seeker Zusshi", pets = { "battlepet:1006:25:4:1850:280:280", "battlepet:1005:25:4:1657:280:311", "battlepet:1004:25:4:1657:280:311" } },
	{ headerID = 424, npcID = 66741, mapID = 390, name = "Aki the Chosen", pets = { "battlepet:1012:25:5:1600:300:375", "battlepet:1011:25:5:1769:334:300", "battlepet:1010:25:5:1600:334:334" } },
	{ headerID = 424, npcID = 66734, mapID = 376, name = "Farmer Nishi", pets = { "battlepet:997:25:4:1657:311:280", "battlepet:996:25:4:1850:280:280", "battlepet:995:25:4:1657:280:311" } },
	{ headerID = 276, npcID = 66815, mapID = 207, name = "Bordin Steadyfist", pets = { "battlepet:985:25:4:1657:311:280", "battlepet:984:25:4:1657:280:311", "battlepet:983:25:4:1850:280:280" } },
	{ headerID = 113, npcID = 115307, mapID = 120, name = "Algalon the Observer", pets = { "battlepet:1971:25:5:1647:352:343", "battlepet:1972:25:5:1647:343:352", "battlepet:1973:25:5:2069:319:262" } },
	{ headerID = 113, npcID = 66635, mapID = 117, name = "Beegle Blastfuse", pets = { "battlepet:967:25:3:1400:289:289", "battlepet:966:25:3:1546:260:289", "battlepet:965:25:3:1481:276:276" } },
	{ headerID = 113, npcID = 66639, mapID = 121, name = "Gutretch", pets = { "battlepet:976:25:3:1546:289:260", "battlepet:975:25:3:1725:260:260", "battlepet:974:25:3:1400:289:289" } },
	{ headerID = 113, npcID = 66675, mapID = 118, name = "Major Payne", pets = { "battlepet:979:25:4:1850:280:280", "battlepet:978:25:4:1500:311:311", "battlepet:977:25:4:1657:280:311" } },
	{ headerID = 113, npcID = 66636, mapID = 127, name = "Nearly Headless Jacob", pets = { "battlepet:970:25:3:1400:289:289", "battlepet:969:25:3:1546:260:289", "battlepet:968:25:3:1546:289:260" } },
	{ headerID = 113, npcID = 66638, mapID = 115, name = "Okrut Dragonwaste", pets = { "battlepet:973:25:3:1400:289:289", "battlepet:972:25:3:1546:260:289", "battlepet:971:25:3:1546:289:260" } },
	{ headerID = 101, npcID = 66557, mapID = 104, name = "Bloodknight Antari", pets = { "battlepet:964:24:3:1426:265:265", "battlepet:963:24:3:1488:278:250", "battlepet:962:24:3:1348:278:278" } },
	{ headerID = 101, npcID = 66553, mapID = 111, name = "Morulu The Elder", pets = { "battlepet:961:23:2:1204:276:221", "battlepet:960:23:2:1204:276:221", "battlepet:959:23:2:1204:246:246" } },
	{ headerID = 101, npcID = 66552, mapID = 107, name = "Narrok", pets = { "battlepet:958:22:2:1222:224:224", "battlepet:957:22:2:1156:235:235", "battlepet:956:22:2:1420:211:211" } },
	{ headerID = 101, npcID = 66550, mapID = 100, name = "Nicki Tinytech", pets = { "battlepet:952:20:2:1168:214:192", "battlepet:951:20:2:1168:214:192", "battlepet:950:20:2:1300:192:192" } },
	{ headerID = 101, npcID = 66551, mapID = 102, name = "Ras'an", pets = { "battlepet:955:21:2:1108:202:252", "battlepet:954:21:2:1171:214:214", "battlepet:953:21:2:1360:202:202" } },
	{ headerID = 407, npcID = 67370, mapID = 407, name = "Jeremy Feasel", pets = { "battlepet:1065:25:4:1587:329:276", "battlepet:1067:25:4:1745:294:280", "battlepet:1066:25:4:1570:311:294" } },
	{ headerID = 407, npcID = 85519, mapID = 407, name = "Christoph VonFeasel", pets = { "battlepet:1477:25:5:1600:334:315", "battlepet:1476:25:5:1600:375:281", "battlepet:1475:25:5:1975:300:281" } },
	{ headerID = 12, npcID = 162465, mapID = 1527, name = "Aqir Sandcrawler", pets = { "battlepet:2856:25:5:2840:395:403" } },
	{ headerID = 12, npcID = 162466, mapID = 1527, name = "Blotto", pets = { "battlepet:2857:25:5:3246:278:375" } },
	{ headerID = 12, npcID = 162458, mapID = 1527, name = "Retinus the Seeker", pets = { "battlepet:2854:25:5:3090:320:399" } },
	{ headerID = 12, npcID = 162461, mapID = 1527, name = "Whispers", pets = { "battlepet:2855:25:5:2856:473:197" } },
	{ headerID = 12, npcID = 115286, mapID = 10, name = "Crysa", pets = { "battlepet:1983:25:4:1500:350:280", "battlepet:1981:25:4:1500:280:350", "battlepet:1982:25:4:1850:280:280" } },
	{ headerID = 12, npcID = 66819, mapID = 198, name = "Brok", pets = { "battlepet:982:25:4:1500:280:350", "battlepet:981:25:4:1500:311:311", "battlepet:980:25:4:1850:280:280" } },
	{ headerID = 12, npcID = 66824, mapID = 249, name = "Obalis", pets = { "battlepet:991:25:4:1500:311:311", "battlepet:990:25:4:1500:280:350", "battlepet:989:25:4:1657:280:311" } },
	{ headerID = 12, npcID = 66466, mapID = 83, name = "Stone Cold Trixxy", pets = { "battlepet:929:19:2:1115:182:203", "battlepet:928:19:2:1012:203:203", "battlepet:927:19:2:1012:182:228" } },
	{ headerID = 12, npcID = 66412, mapID = 80, name = "Elena Flutterfly", pets = { "battlepet:926:17:2:916:182:182", "battlepet:925:17:2:1008:182:163", "battlepet:924:17:2:1008:163:181" } },
	{ headerID = 12, npcID = 66442, mapID = 77, name = "Zoltan", pets = { "battlepet:923:16:2:1108:144:154", "battlepet:922:16:2:868:192:154", "battlepet:921:16:2:954:171:154" } },
	{ headerID = 12, npcID = 66452, mapID = 64, name = "Kela Grimtotem", pets = { "battlepet:917:15:2:1000:144:144", "battlepet:916:15:2:820:160:160", "battlepet:915:15:2:901:160:144" } },
	{ headerID = 12, npcID = 66436, mapID = 70, name = "Grazzle the Great", pets = { "battlepet:913:14:2:772:158:141", "battlepet:912:14:2:772:176:126", "battlepet:911:14:2:848:158:126" } },
	{ headerID = 12, npcID = 66352, mapID = 69, name = "Traitor Gluk", pets = { "battlepet:906:13:2:724:125:156", "battlepet:905:13:2:724:139:139", "battlepet:904:13:2:794:125:139" } },
	{ headerID = 12, npcID = 66422, mapID = 199, name = "Cassandra Kaboom", pets = { "battlepet:909:11:2:628:106:132", "battlepet:908:11:2:628:117:117", "battlepet:907:11:2:687:106:117" } },
	{ headerID = 12, npcID = 66372, mapID = 66, name = "Merda Stronghoof", pets = { "battlepet:902:9:1:541:79:88", "battlepet:901:9:1:595:79:79", "battlepet:900:9:1:595:79:79" } },
	{ headerID = 12, npcID = 66137, mapID = 65, name = "Zonya the Sadist", pets = { "battlepet:899:7:1:408:69:69", "battlepet:898:7:1:427:65:65", "battlepet:897:7:1:443:62:69" } },
	{ headerID = 12, npcID = 66136, mapID = 63, name = "Analynn", pets = { "battlepet:896:5:1:375:44:44", "battlepet:895:5:1:320:49:49", "battlepet:894:5:1:320:44:55" } },
	{ headerID = 12, npcID = 66135, mapID = 10, name = "Dagra the Fierce", pets = { "battlepet:893:3:1:240:28:28", "battlepet:892:3:1:232:29:29", "battlepet:891:3:1:232:26:33" } },
	{ headerID = 12, npcID = 66126, mapID = 1, name = "Zunta", pets = { "battlepet:890:2:1:194:19:19", "battlepet:889:2:1:194:19:19" } },
	{ headerID = 13, npcID = 124617, mapID = 30, name = "Environeer Bert", pets = { "battlepet:2068:25:4:1920:346:241", "battlepet:2067:25:4:1500:332:350", "battlepet:2066:25:4:1789:297:311" } },
	{ headerID = 13, npcID = 66822, mapID = 241, name = "Goz Banefury", pets = { "battlepet:988:25:4:1500:311:311", "battlepet:987:25:4:1657:280:311", "battlepet:986:25:4:1500:350:280" } },
	{ headerID = 13, npcID = 66522, mapID = 42, name = "Lydia Accoste", pets = { "battlepet:949:19:2:1012:203:203", "battlepet:948:19:2:1012:182:228", "battlepet:947:19:2:1115:182:203" } },
	{ headerID = 13, npcID = 66520, mapID = 36, name = "Durin Darkhammer", pets = { "battlepet:946:17:2:916:163:204", "battlepet:945:17:2:1008:182:163", "battlepet:944:17:2:1120:163:163" } },
	{ headerID = 13, npcID = 66518, mapID = 51, name = "Everessa", pets = { "battlepet:943:16:2:954:154:171", "battlepet:942:16:2:1060:154:154", "battlepet:941:16:2:868:171:171" } },
	{ headerID = 13, npcID = 66515, mapID = 32, name = "Kortas Darkhammer", pets = { "battlepet:939:15:2:901:160:144", "battlepet:938:15:2:901:144:160", "battlepet:937:15:2:820:160:160" } },
	{ headerID = 13, npcID = 66512, mapID = 23, name = "Deiza Plaguehorn", pets = { "battlepet:936:14:2:814:143:143", "battlepet:935:14:2:772:150:150", "battlepet:934:14:2:940:134:134" } },
	{ headerID = 13, npcID = 66478, mapID = 26, name = "David Kosse", pets = { "battlepet:933:13:2:724:125:156", "battlepet:932:13:2:880:125:125", "battlepet:931:13:2:794:125:139" } },
	{ headerID = 13, npcID = 65656, mapID = 210, name = "Bill Buckler", pets = { "battlepet:888:11:2:661:112:112", "battlepet:887:11:2:628:117:117", "battlepet:886:11:2:687:106:117" } },
	{ headerID = 13, npcID = 63194, mapID = 50, name = "Steven Lisbane", pets = { "battlepet:885:9:1:496:88:88", "battlepet:884:9:1:496:88:88", "battlepet:883:9:1:595:79:79" } },
	{ headerID = 13, npcID = 65655, mapID = 47, name = "Eric Davidson", pets = { "battlepet:882:7:1:443:62:69", "battlepet:881:7:1:408:69:69", "battlepet:880:7:1:443:69:62" } },
	{ headerID = 13, npcID = 65651, mapID = 49, name = "Lindsay", pets = { "battlepet:879:5:1:345:49:44", "battlepet:878:5:1:334:47:47", "battlepet:877:5:1:345:44:49" } },
	{ headerID = 13, npcID = 65648, mapID = 52, name = "Old MacDonald", pets = { "battlepet:876:3:1:247:29:26", "battlepet:875:3:1:232:29:29", "battlepet:874:3:1:240:28:28" } },
	{ headerID = 13, npcID = 64330, mapID = 37, name = "Julia Stevens", pets = { "battlepet:873:2:1:194:19:19", "battlepet:872:2:1:194:19:19" } },
}

local byNpc = {}
local byHeader = {}
local headerByID = {}
local headerOrder = {}
-- WoW 12.1 restricted-instance fallbacks: unique species/name → npcID (false = ambiguous).
-- Lead (slot-1) species is preferred: WC trash shares backline species (1987/1988/1989),
-- so an all-pets map would refuse to identify Deviate Smallclaw/Chomper/Flapper.
local speciesLeadToNpc = {}
local speciesAnyToNpc = {}
local nameToNpc = {}

for i = 1, #HEADERS do
	local header = HEADERS[i]
	headerByID[header.id] = header
	headerOrder[i] = header.id
	byHeader[header.id] = {}
end

local function markUnique(map, key, npcID)
	if key == nil or key == "" then
		return
	end
	local existing = map[key]
	if existing and existing ~= npcID then
		map[key] = false
	elseif existing ~= false then
		map[key] = npcID
	end
end

local function speciesFromPet(pet)
	if type(pet) == "string" then
		return tonumber(pet:match("^battlepet:(%d+)"))
	end
	if type(pet) == "number" then
		return pet
	end
	return nil
end

for i = 1, #TARGETS do
	local row = TARGETS[i]
	byNpc[row.npcID] = row
	local list = byHeader[row.headerID]
	if list then
		list[#list + 1] = row
	end

	if type(row.name) == "string" and row.name ~= "" then
		markUnique(nameToNpc, row.name, row.npcID)
		markUnique(nameToNpc, strlower(row.name), row.npcID)
	end

	local pets = row.pets
	if type(pets) == "table" then
		local lead = speciesFromPet(pets[1])
		if lead then
			markUnique(speciesLeadToNpc, lead, row.npcID)
		end
		-- Also keep unique non-lead mappings for swarm clicks (pet 2/3 as the unit).
		for p = 1, #pets do
			local speciesID = speciesFromPet(pets[p])
			if speciesID then
				markUnique(speciesAnyToNpc, speciesID, row.npcID)
			end
		end
	end
end

function ns.notableData:IsNotable(npcID)
	return byNpc[npcID] ~= nil
end

function ns.notableData:Get(npcID)
	return byNpc[npcID]
end

function ns.notableData:GetName(npcID)
	local row = byNpc[npcID]
	return row and row.name or nil
end

-- Unique notable mapping for UnitBattlePetSpeciesID fallback (nil if unknown/ambiguous).
-- Prefer lead-species matches so shared dungeon backline pets don't block identification.
function ns.notableData:GetNpcIDBySpecies(speciesID)
	local lead = speciesLeadToNpc[speciesID]
	if type(lead) == "number" then
		return lead
	end
	local any = speciesAnyToNpc[speciesID]
	if type(any) == "number" then
		return any
	end
	return nil
end

-- Unique notable mapping for public UnitName fallback (nil if unknown/ambiguous).
function ns.notableData:GetNpcIDByName(name)
	if type(name) ~= "string" or name == "" then
		return nil
	end
	name = name:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%.+$", ""):gsub("%s+$", "")
	local npcID = nameToNpc[name] or nameToNpc[strlower(name)]
	if type(npcID) == "number" then
		return npcID
	end
	-- Truncated nameplates such as "Growing Ecto..."
	if #name >= 8 then
		local prefix = strlower(name)
		local hits, only, count = {}, nil, 0
		for known, id in pairs(nameToNpc) do
			if type(known) == "string" and type(id) == "number" and #known >= #name and strlower(known):sub(1, #prefix) == prefix then
				if not hits[id] then
					hits[id] = true
					count = count + 1
					only = id
				end
			end
		end
		if count == 1 then
			return only
		end
	end
	return nil
end

function ns.notableData:GetPets(npcID)
	local row = byNpc[npcID]
	return (row and row.pets) or {}
end

function ns.notableData:GetHeader(npcID)
	local row = byNpc[npcID]
	if not row then
		return nil
	end
	return headerByID[row.headerID]
end

function ns.notableData:GetHeaderByID(headerID)
	return headerByID[headerID]
end

function ns.notableData:AllHeaders()
	return ipairs(headerOrder)
end

function ns.notableData:GetHeaderOrder()
	return headerOrder
end

function ns.notableData:AllInHeader(headerID)
	return ipairs(byHeader[headerID] or {})
end

function ns.notableData:GetInHeader(headerID)
	return byHeader[headerID] or {}
end

function ns.notableData:AllTargets()
	return ipairs(TARGETS)
end

-- Parse "battlepet:species:level:rarity:health:power:speed" (or species-only fallback).
function ns.notableData:ParseEnemyPet(link)
	if type(link) == "number" then
		return { speciesID = link, level = 25, rarity = 0, health = 0, power = 0, speed = 0 }
	end
	if type(link) ~= "string" then
		return nil
	end
	local speciesID, level, rarity, health, power, speed = link:match("^battlepet:(%d+):(%d+):(%d+):(%d+):(%d+):(%d+)")
	if not speciesID then
		speciesID = link:match("^battlepet:(%d+)")
		if not speciesID then
			return nil
		end
		return { speciesID = tonumber(speciesID), level = 25, rarity = 0, health = 0, power = 0, speed = 0 }
	end
	return {
		speciesID = tonumber(speciesID),
		level = tonumber(level) or 25,
		rarity = tonumber(rarity) or 0,
		health = tonumber(health) or 0,
		power = tonumber(power) or 0,
		speed = tonumber(speed) or 0,
	}
end

-- Display info for an enemy pet link (icon, name, type, abilities).
function ns.notableData:GetEnemyDisplay(link)
	local parsed = self:ParseEnemyPet(link)
	if not parsed or not parsed.speciesID then
		return nil
	end
	local speciesID = parsed.speciesID
	local name, icon, petType
	local ok, speciesName, speciesIcon, speciesType = pcall(C_PetJournal.GetPetInfoBySpeciesID, speciesID)
	if ok then
		name, icon, petType = speciesName, speciesIcon, speciesType
	end
	local function abilityIDFrom(entry)
		if type(entry) == "number" then
			return entry
		end
		if type(entry) == "table" then
			return entry.abilityID or entry[1]
		end
		return nil
	end

	local abilities = {}
	if C_PetJournal.GetPetAbilityListTable then
		local aok, ids = pcall(C_PetJournal.GetPetAbilityListTable, speciesID)
		if aok and type(ids) == "table" then
			for i = 1, math.min(3, #ids) do
				abilities[i] = abilityIDFrom(ids[i])
			end
		end
	elseif C_PetJournal.GetPetAbilityList then
		local aok, a1, a2, a3 = pcall(C_PetJournal.GetPetAbilityList, speciesID)
		if aok then
			if type(a1) == "table" and not a1.abilityID then
				for i = 1, math.min(3, #a1) do
					abilities[i] = abilityIDFrom(a1[i])
				end
			else
				abilities[1] = abilityIDFrom(a1)
				abilities[2] = abilityIDFrom(a2)
				abilities[3] = abilityIDFrom(a3)
			end
		end
	end
	return {
		speciesID = speciesID,
		name = name or ("Species " .. speciesID),
		icon = icon or "Interface\\Icons\\INV_Misc_QuestionMark",
		petType = petType,
		level = parsed.level,
		rarity = parsed.rarity,
		health = parsed.health,
		power = parsed.power,
		speed = parsed.speed,
		abilities = abilities,
	}
end
