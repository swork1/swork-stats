-- SworkStats: inline stat conversions + attributed summary vs equipped gear.
-- WoW Forever 1.60 (interface 16001). No settings, no SavedVariables.
-- Conventions: raw stats parsed from a hidden scanning tooltip and cached by
-- link; derived conversions are recomputed per tooltip from those raw totals.

local addonName = ...
local enabled = true

-- =====================================================================
-- 1. Conversion data (CamelotLogic values, level indexed 1..60)
-- =====================================================================

local AP_PER_STR = {
  WARRIOR = 2, PALADIN = 2, SHAMAN = 2, DRUID = 2,
  HUNTER = 1, MAGE = 1, PRIEST = 1, ROGUE = 1, WARLOCK = 1,
}
local RAP_PER_AGI = { HUNTER = 2, ROGUE = 1, WARRIOR = 1 } -- others: none
local ARMOR_PER_AGI = 2 -- all classes
local BLOCK_VALUE_PER_STR = { WARRIOR = 0.05, PALADIN = 0.05, SHAMAN = 0.05 } -- others: none
local HP_PER_STA = 15
local MANA_PER_INT = 15
local DEFENSE_PER_POINT = 0.04 -- % dodge/parry/block/miss/crit-avoid per defense point
-- Armor damage reduction: absent from CamelotLogic, vanilla classic constants.
local ARMOR_DR_K1 = 85 -- fallback, unverified on Forever
local ARMOR_DR_K2 = 400 -- fallback, unverified on Forever

-- Melee/ranged crit % per agility, by class, levels 1..60.
local CRIT_PER_AGI = {
  WARRIOR = {0.2500,0.2381,0.2381,0.2273,0.2174,0.2083,0.2083,0.2000,0.1923,0.1923,0.1852,0.1786,0.1667,0.1613,0.1563,0.1515,0.1471,0.1389,0.1351,0.1282,0.1282,0.1250,0.1190,0.1163,0.1111,0.1087,0.1064,0.1020,0.1000,0.0962,0.0943,0.0926,0.0893,0.0877,0.0847,0.0833,0.0820,0.0794,0.0781,0.0758,0.0735,0.0725,0.0704,0.0694,0.0676,0.0667,0.0649,0.0633,0.0625,0.0610,0.0595,0.0588,0.0575,0.0562,0.0549,0.0543,0.0532,0.0521,0.0510,0.0500},
  PALADIN = {0.2150,0.2048,0.2048,0.1955,0.1955,0.1870,0.1870,0.1792,0.1792,0.1720,0.1720,0.1654,0.1536,0.1536,0.1433,0.1433,0.1387,0.1303,0.1303,0.1229,0.1194,0.1194,0.1132,0.1103,0.1075,0.1049,0.1024,0.1000,0.0977,0.0935,0.0915,0.0915,0.0878,0.0860,0.0827,0.0811,0.0811,0.0782,0.0768,0.0741,0.0729,0.0729,0.0705,0.0694,0.0672,0.0662,0.0652,0.0632,0.0623,0.0606,0.0597,0.0589,0.0573,0.0566,0.0551,0.0544,0.0538,0.0524,0.0518,0.0506},
  HUNTER = {0.2174,0.2083,0.2000,0.1852,0.1786,0.1724,0.1667,0.1613,0.1515,0.1471,0.1351,0.1190,0.1087,0.1000,0.0909,0.0862,0.0806,0.0746,0.0704,0.0658,0.0633,0.0595,0.0568,0.0538,0.0515,0.0495,0.0472,0.0455,0.0435,0.0417,0.0407,0.0391,0.0376,0.0365,0.0352,0.0342,0.0331,0.0321,0.0311,0.0303,0.0296,0.0287,0.0279,0.0272,0.0265,0.0259,0.0253,0.0245,0.0239,0.0234,0.0229,0.0224,0.0219,0.0213,0.0209,0.0206,0.0201,0.0197,0.0192,0.0189},
  ROGUE = {0.4348,0.4167,0.4000,0.3704,0.3571,0.3448,0.3226,0.3125,0.3030,0.2857,0.2564,0.2326,0.2083,0.1923,0.1724,0.1613,0.1515,0.1408,0.1316,0.1235,0.1163,0.1111,0.1053,0.1010,0.0952,0.0909,0.0877,0.0840,0.0806,0.0769,0.0746,0.0719,0.0694,0.0671,0.0645,0.0625,0.0610,0.0592,0.0575,0.0556,0.0541,0.0526,0.0513,0.0498,0.0483,0.0472,0.0461,0.0450,0.0441,0.0427,0.0418,0.0410,0.0400,0.0392,0.0383,0.0375,0.0368,0.0360,0.0353,0.0345},
  PRIEST = {0.1000,0.1000,0.1000,0.0952,0.0952,0.0952,0.0952,0.0909,0.0909,0.0909,0.0909,0.0870,0.0870,0.0870,0.0870,0.0833,0.0833,0.0833,0.0800,0.0800,0.0800,0.0800,0.0769,0.0769,0.0769,0.0741,0.0741,0.0741,0.0714,0.0714,0.0714,0.0690,0.0690,0.0690,0.0667,0.0667,0.0667,0.0645,0.0645,0.0645,0.0625,0.0625,0.0606,0.0606,0.0606,0.0588,0.0588,0.0571,0.0571,0.0571,0.0556,0.0556,0.0541,0.0541,0.0526,0.0526,0.0513,0.0513,0.0500,0.0500},
  SHAMAN = {0.1650,0.1650,0.1571,0.1571,0.1500,0.1500,0.1500,0.1435,0.1435,0.1375,0.1375,0.1320,0.1320,0.1269,0.1222,0.1179,0.1179,0.1138,0.1138,0.1065,0.1065,0.1031,0.1031,0.0100,0.0971,0.0943,0.0943,0.0917,0.0917,0.0868,0.0868,0.0846,0.0825,0.0825,0.0786,0.0767,0.0767,0.0750,0.0750,0.0717,0.0702,0.0702,0.0688,0.0673,0.0660,0.0647,0.0635,0.0623,0.0623,0.0600,0.0589,0.0579,0.0579,0.0569,0.0550,0.0541,0.0532,0.0532,0.0524,0.0508},
  MAGE = {0.0900,0.0900,0.0900,0.0857,0.0857,0.0857,0.0857,0.0857,0.0857,0.0818,0.0818,0.0818,0.0818,0.0818,0.0783,0.0783,0.0783,0.0783,0.0783,0.0750,0.0750,0.0750,0.0750,0.0720,0.0720,0.0720,0.0720,0.0720,0.0692,0.0692,0.0692,0.0692,0.0667,0.0667,0.0667,0.0643,0.0643,0.0643,0.0643,0.0621,0.0621,0.0621,0.0621,0.0600,0.0600,0.0600,0.0581,0.0581,0.0581,0.0563,0.0563,0.0563,0.0545,0.0545,0.0545,0.0529,0.0529,0.0529,0.0514,0.0514},
  WARLOCK = {0.1500,0.1500,0.1429,0.1429,0.1429,0.1364,0.1364,0.1364,0.1304,0.1304,0.1250,0.1250,0.1250,0.1200,0.1154,0.1111,0.1111,0.1111,0.1071,0.1034,0.1000,0.1000,0.0968,0.0968,0.0909,0.0909,0.0909,0.0882,0.0882,0.0833,0.0833,0.0811,0.0811,0.0789,0.0769,0.0750,0.0732,0.0732,0.0714,0.0698,0.0682,0.0682,0.0667,0.0667,0.0638,0.0625,0.0625,0.0612,0.0600,0.0588,0.0577,0.0577,0.0566,0.0556,0.0545,0.0536,0.0526,0.0517,0.0517,0.0500},
  DRUID = {0.2050,0.2050,0.1952,0.1952,0.1864,0.1864,0.1783,0.1783,0.1708,0.1577,0.1519,0.1519,0.1464,0.1464,0.1367,0.1367,0.1323,0.1281,0.1281,0.1139,0.1139,0.1108,0.1079,0.1079,0.1025,0.1025,0.1000,0.0976,0.0976,0.0891,0.0872,0.0872,0.0854,0.0837,0.0820,0.0804,0.0788,0.0788,0.0774,0.0719,0.0707,0.0707,0.0695,0.0683,0.0661,0.0651,0.0651,0.0641,0.0631,0.0594,0.0586,0.0577,0.0569,0.0569,0.0554,0.0547,0.0539,0.0532,0.0526,0.0500},
}
-- Dodge per agility = crit per agility, doubled for hunters and rogues.
local DODGE_X2 = { HUNTER = true, ROGUE = true }

-- Spell crit % per intellect, by class, levels 1..60. Warriors/rogues: none.
local SPELL_CRIT_PER_INT = {
  PALADIN = {0.0750,0.0714,0.0714,0.0682,0.0682,0.0652,0.0625,0.0625,0.0600,0.0600,0.0577,0.0556,0.0536,0.0517,0.0484,0.0484,0.0469,0.0441,0.0441,0.0417,0.0405,0.0395,0.0385,0.0375,0.0357,0.0349,0.0349,0.0333,0.0326,0.0313,0.0306,0.0300,0.0294,0.0288,0.0278,0.0273,0.0268,0.0259,0.0254,0.0246,0.0242,0.0238,0.0231,0.0231,0.0224,0.0221,0.0214,0.0208,0.0205,0.0200,0.0197,0.0195,0.0190,0.0188,0.0183,0.0181,0.0179,0.0172,0.0170,0.0167},
  HUNTER = {0.0700,0.0667,0.0667,0.0636,0.0636,0.0609,0.0609,0.0583,0.0583,0.0560,0.0560,0.0538,0.0500,0.0500,0.0467,0.0467,0.0452,0.0424,0.0424,0.0400,0.0389,0.0389,0.0368,0.0359,0.0350,0.0341,0.0333,0.0326,0.0318,0.0304,0.0298,0.0298,0.0286,0.0280,0.0269,0.0264,0.0264,0.0255,0.0250,0.0241,0.0237,0.0237,0.0230,0.0226,0.0219,0.0215,0.0212,0.0206,0.0203,0.0197,0.0194,0.0192,0.0187,0.0184,0.0179,0.0177,0.0175,0.0171,0.0169,0.0165},
  PRIEST = {0.1909,0.1826,0.1750,0.1680,0.1556,0.1500,0.1448,0.1400,0.1355,0.1273,0.1167,0.1050,0.0977,0.0875,0.0808,0.0764,0.0700,0.0667,0.0627,0.0583,0.0560,0.0525,0.0506,0.0477,0.0457,0.0438,0.0420,0.0404,0.0389,0.0372,0.0359,0.0347,0.0336,0.0323,0.0313,0.0304,0.0294,0.0286,0.0278,0.0269,0.0263,0.0255,0.0249,0.0241,0.0235,0.0230,0.0223,0.0219,0.0213,0.0208,0.0204,0.0199,0.0195,0.0191,0.0186,0.0183,0.0179,0.0176,0.0171,0.0168},
  SHAMAN = {0.1286,0.1227,0.1174,0.1174,0.1125,0.1080,0.1038,0.1000,0.0964,0.0964,0.0900,0.0844,0.0771,0.0730,0.0675,0.0643,0.0614,0.0574,0.0551,0.0519,0.0500,0.0482,0.0458,0.0443,0.0422,0.0409,0.0397,0.0380,0.0370,0.0355,0.0342,0.0333,0.0321,0.0314,0.0303,0.0293,0.0287,0.0278,0.0273,0.0262,0.0257,0.0252,0.0245,0.0239,0.0233,0.0227,0.0223,0.0218,0.0213,0.0208,0.0203,0.0200,0.0194,0.0191,0.0186,0.0184,0.0180,0.0175,0.0173,0.0169},
  MAGE = {0.1920,0.1846,0.1778,0.1655,0.1600,0.1548,0.1500,0.1455,0.1371,0.1333,0.1231,0.1091,0.1021,0.0857,0.0787,0.0750,0.0706,0.0667,0.0632,0.0593,0.0571,0.0539,0.0522,0.0495,0.0475,0.0457,0.0436,0.0397,0.0381,0.0366,0.0358,0.0345,0.0336,0.0327,0.0316,0.0308,0.0298,0.0291,0.0282,0.0276,0.0270,0.0253,0.0247,0.0241,0.0235,0.0231,0.0225,0.0220,0.0215,0.0211,0.0207,0.0203,0.0199,0.0194,0.0190,0.0181,0.0177,0.0175,0.0171,0.0168},
  WARLOCK = {0.1500,0.1435,0.1375,0.1320,0.1269,0.1222,0.1179,0.1138,0.1100,0.1065,0.0971,0.0892,0.0825,0.0767,0.0717,0.0688,0.0635,0.0600,0.0569,0.0541,0.0516,0.0493,0.0471,0.0446,0.0429,0.0418,0.0398,0.0384,0.0367,0.0355,0.0347,0.0333,0.0324,0.0311,0.0303,0.0295,0.0284,0.0277,0.0268,0.0262,0.0256,0.0248,0.0243,0.0236,0.0229,0.0224,0.0220,0.0214,0.0209,0.0204,0.0200,0.0195,0.0191,0.0186,0.0182,0.0179,0.0176,0.0172,0.0168,0.0165},
  DRUID = {0.1455,0.1391,0.1333,0.1280,0.1231,0.1185,0.1143,0.1143,0.1103,0.1000,0.0941,0.0865,0.0821,0.0762,0.0696,0.0667,0.0627,0.0604,0.0571,0.0525,0.0508,0.0485,0.0471,0.0444,0.0427,0.0416,0.0400,0.0390,0.0372,0.0352,0.0344,0.0330,0.0323,0.0314,0.0302,0.0296,0.0288,0.0281,0.0274,0.0260,0.0256,0.0248,0.0244,0.0237,0.0232,0.0227,0.0222,0.0218,0.0212,0.0205,0.0201,0.0196,0.0194,0.0189,0.0185,0.0182,0.0179,0.0176,0.0172,0.0167},
}

-- Mana/health regen per spirit: CamelotLogic switches on spirit > 50
-- (its comments say below/above level 20). MP5 = 5 * per-second rate.
-- No base (stat-less) regen is included, so zero spirit contributes zero.
local MP5_PER_SPI_LOW = 1.25 -- 5 * 0.25, all caster classes
local MP5_PER_SPI_HIGH = { PALADIN = 0.625, HUNTER = 0.625, PRIEST = 0.625,
  SHAMAN = 0.625, MAGE = 0.625, WARLOCK = 0.625, DRUID = 0.625 } -- 5 * 0.125
local HP5_PER_SPI_LOW = { WARRIOR = 5.625, PALADIN = 0.97, HUNTER = 1.4025,
  ROGUE = 5.0, PRIEST = 0.4755, SHAMAN = 1.071435, MAGE = 0.4675,
  WARLOCK = 0.5275, DRUID = 0.56 } -- 5 * OCTRegenHP
local HP5_PER_SPI_HIGH = { WARRIOR = 1.875, PALADIN = 0.47, HUNTER = 0.4675,
  ROGUE = 1.666665, PRIEST = 0.1585, SHAMAN = 0.357145, MAGE = 0.1575,
  WARLOCK = 0.18, DRUID = 0.238 } -- 5 * RegenHPPerSpt

local function critPerAgi(class, level)
  local t = CRIT_PER_AGI[class]
  if not t then return 0 end
  return t[level] or t[60] or 0
end
local function dodgePerAgi(class, level)
  local v = critPerAgi(class, level)
  if DODGE_X2[class] then v = v * 2 end
  return v
end
local function spellCritPerInt(class, level)
  local t = SPELL_CRIT_PER_INT[class]
  if not t then return 0 end
  return t[level] or t[60] or 0
end
local function mp5PerSpi(class, spi)
  if spi and spi > 50 then return MP5_PER_SPI_HIGH[class] or 0 end
  if MP5_PER_SPI_HIGH[class] then return MP5_PER_SPI_LOW end
  return 0
end
local function hp5PerSpi(class, spi)
  if spi and spi > 50 then return HP5_PER_SPI_HIGH[class] or 0 end
  return HP5_PER_SPI_LOW[class] or 0
end

-- =====================================================================
-- 2. Line parser (input is one cleaned, lowercased tooltip line)
--    Returns internal stat key and amount, or nil. Set bonus lines and
--    Use: lines are rejected by the caller before this is consulted for
--    totals; they are also rejected here so inline rewrites skip them.
-- =====================================================================

local SCHOOLS = { "fire", "frost", "nature", "shadow", "arcane", "holy" }

local function isSchool(word)
  for i = 1, #SCHOOLS do
    if SCHOOLS[i] == word then return true end
  end
  return false
end

-- Match helpers: each returns key, amount or nil.
local function matchNum(body, pattern)
  local n = string.match(body, pattern)
  if n then return tonumber(n) end
  return nil
end

local function parseLineBody(body)
  local n
  -- Resistances (six schools), several phrasings.
  local school, amt = string.match(body, "^%+(%d+) (%a+) resistance")
  if school and isSchool(school) then
    return "RES_" .. string.upper(school), tonumber(amt)
  end
  school, amt = string.match(body, "(%a+) resistance%s*%+(%d+)")
  if school and isSchool(school) then
    return "RES_" .. string.upper(school), tonumber(amt)
  end
  school, amt = string.match(body, "resistance to (%a+) by (%d+)")
  if school and isSchool(school) then
    return "RES_" .. string.upper(school), tonumber(amt)
  end
  school, amt = string.match(body, "(%a+) resistance by (%d+)")
  if school and isSchool(school) then
    return "RES_" .. string.upper(school), tonumber(amt)
  end
  -- Spell hit/crit before generic hit/crit.
  n = matchNum(body, "chance to hit with spells by ([%d%.]+)%%")
  if n then return "SPELLHITPCT", n end
  n = matchNum(body, "hit with spells by ([%d%.]+)%%")
  if n then return "SPELLHITPCT", n end
  n = matchNum(body, "chance to crit with spells by ([%d%.]+)%%")
  if n then return "SPELLCRITPCT", n end
  n = matchNum(body, "crit with spells by ([%d%.]+)%%")
  if n then return "SPELLCRITPCT", n end
  -- Spell damage / healing.
  n = matchNum(body, "damage and healing done by magical spells and effects by up to %+?(%d+)")
  if n then return "SPELLDMG", n end
  n = matchNum(body, "increases healing done by up to %+?(%d+)")
  if n then return "SPELLDMG", n end
  n = matchNum(body, "healing done by up to %+?(%d+)")
  if n then return "SPELLDMG", n end
  n = matchNum(body, "spell damage %+?(%d+)")
  if n then return "SPELLDMG", n end
  -- MP5 (equip phrasings and plain +N mana per 5 sec).
  n = matchNum(body, "restores (%d+) mana per 5 sec")
  if n then return "MP5", n end
  n = matchNum(body, "(%d+) mana per 5 sec")
  if n then return "MP5", n end
  n = matchNum(body, "(%d+) mana every 5 sec")
  if n then return "MP5", n end
  -- Attack power.
  n = matchNum(body, "^%+(%d+) attack power")
  if n then return "AP", n end
  n = matchNum(body, "increases attack power by (%d+)")
  if n then return "AP", n end
  n = matchNum(body, "attack power %+?(%d+)")
  if n then return "AP", n end
  -- Defense variants.
  n = matchNum(body, "increased defense %+?(%d+)")
  if n then return "DEFENSE", n end
  n = matchNum(body, "increases your defense skill by (%d+)")
  if n then return "DEFENSE", n end
  n = matchNum(body, "increases defense by (%d+)")
  if n then return "DEFENSE", n end
  n = matchNum(body, "defense skill %+?(%d+)")
  if n then return "DEFENSE", n end
  n = matchNum(body, "^defense %+?(%d+)")
  if n then return "DEFENSE", n end
  n = matchNum(body, "^%+(%d+) defense")
  if n then return "DEFENSE", n end
  n = matchNum(body, "(%d+) defense")
  if n then return "DEFENSE", n end
  -- Block value (before block chance, whose patterns carry a %).
  n = matchNum(body, "^%+(%d+) block value")
  if n then return "BLOCKVALUE", n end
  n = matchNum(body, "block value of your shield by (%d+)")
  if n then return "BLOCKVALUE", n end
  n = matchNum(body, "block value by (%d+)")
  if n then return "BLOCKVALUE", n end
  n = matchNum(body, "block value %+?(%d+)")
  if n then return "BLOCKVALUE", n end
  -- Dodge / parry / block chance.
  n = matchNum(body, "chance to dodge by ([%d%.]+)%%")
  if n then return "DODGEPCT", n end
  n = matchNum(body, "dodge by ([%d%.]+)%%")
  if n then return "DODGEPCT", n end
  n = matchNum(body, "^([%d%.]+)%% dodge")
  if n then return "DODGEPCT", n end
  n = matchNum(body, "chance to parry by ([%d%.]+)%%")
  if n then return "PARRYPCT", n end
  n = matchNum(body, "parry by ([%d%.]+)%%")
  if n then return "PARRYPCT", n end
  n = matchNum(body, "^([%d%.]+)%% parry")
  if n then return "PARRYPCT", n end
  n = matchNum(body, "chance to block by ([%d%.]+)%%")
  if n then return "BLOCKPCT", n end
  n = matchNum(body, "block by ([%d%.]+)%%")
  if n then return "BLOCKPCT", n end
  n = matchNum(body, "^([%d%.]+)%% block")
  if n then return "BLOCKPCT", n end
  -- Hit (generic melee/ranged/spell items use one flat pool here).
  n = matchNum(body, "chance to hit by ([%d%.]+)%%")
  if n then return "HITPCT", n end
  n = matchNum(body, "^([%d%.]+)%% hit")
  if n then return "HITPCT", n end
  n = matchNum(body, "hit by ([%d%.]+)%%")
  if n then return "HITPCT", n end
  -- Crit (melee/ranged share one flat pool).
  n = matchNum(body, "chance to crit by ([%d%.]+)%%")
  if n then return "CRITPCT", n end
  n = matchNum(body, "critical strike by ([%d%.]+)%%")
  if n then return "CRITPCT", n end
  n = matchNum(body, "chance to get a critical strike[^%d]*([%d%.]+)%%")
  if n then return "CRITPCT", n end
  n = matchNum(body, "critical hit ([%d%.]+)%%")
  if n then return "CRITPCT", n end
  n = matchNum(body, "^([%d%.]+)%% critical")
  if n then return "CRITPCT", n end
  return nil
end

local CORE_STATS = {
  { "strength", "STR" }, { "agility", "AGI" }, { "stamina", "STA" },
  { "intellect", "INT" }, { "spirit", "SPI" },
}

-- Full-line parse: returns key, amount. Nil for set/use/name/other lines.
local function parseLine(rawText)
  if not rawText then return nil end
  local clean = string.gsub(rawText, "|c%x%x%x%x%x%x%x%x", "")
  clean = string.gsub(clean, "|r", "")
  clean = string.gsub(clean, "|T[^|]*|t", "")
  local lower = string.lower(clean)
  lower = string.gsub(lower, "^%s+", "")
  lower = string.gsub(lower, "%s+$", "")
  if string.match(lower, "^%(%d+%)%s*set:") then return nil end
  if string.sub(lower, 1, 4) == "use:" then return nil end
  local body = lower
  if string.sub(body, 1, 6) == "equip:" then
    body = string.gsub(string.sub(body, 7), "^%s+", "")
  end
  local key, amount = parseLineBody(body)
  if key then return key, amount end
  -- Plain core stat lines: +N Strength (and reversed Strength +N).
  for i = 1, #CORE_STATS do
    local word, statKey = CORE_STATS[i][1], CORE_STATS[i][2]
    local n = matchNum(body, "^%+(%d+) " .. word)
    if not n then n = matchNum(body, word .. "%s*%+(%d+)") end
    if n then return statKey, n end
  end
  -- Armor: bonus line +N Armor, base line N Armor (commas allowed).
  local n = matchNum(body, "^%+(%d+) armor")
  if n then return "ARMOR", n end
  local base = string.match(body, "^([%d,]+)%s+armor")
  if base then return "ARMOR", tonumber((string.gsub(base, ",", ""))) end
  return nil
end

-- =====================================================================
-- 3. Hidden scanning tooltip and raw-stat cache (by item link)
-- =====================================================================

local scanner = nil
local parseCache = {}
local parseCacheCount = 0
local CACHE_LIMIT = 1000

local function getScanner()
  if scanner then return scanner end
  scanner = CreateFrame("GameTooltip", "SworkStatsScanner", nil, "GameTooltipTemplate")
  scanner:SetOwner(WorldFrame, "ANCHOR_NONE")
  -- Pre-create line fonts (StatLogic/RatingBuster pattern): the template's
  -- built-in pool can be too small, which truncates long item tooltips.
  for i = 1, 60 do
    if not _G["SworkStatsScannerTextLeft" .. i] then
      local left = scanner:CreateFontString("SworkStatsScannerTextLeft" .. i, "ARTWORK", "GameTooltipText")
      local right = scanner:CreateFontString("SworkStatsScannerTextRight" .. i, "ARTWORK", "GameTooltipText")
      scanner:AddFontStrings(left, right)
    end
  end
  return scanner
end

-- Create at load, like StatLogic's scanner. Creating the frame lazily inside
-- a tooltip post-call left it unpopulated on Forever (NumLines stayed 0).
getScanner()

local function scannerLineText(index)
  local name = "SworkStatsScannerTextLeft" .. index
  local fs = _G[name]
  if fs and fs.GetText then return fs:GetText() end
  return nil
end

-- Fallback equip slot from scanner line 2 slot wording (lowercased).
local function invTypeFromLine2(line2)
  if not line2 then return nil end
  local s = string.lower(line2)
  if string.find(s, "two%-hand") then return "INVTYPE_2HWEAPON" end
  if string.find(s, "main hand") then return "INVTYPE_WEAPONMAINHAND" end
  if string.find(s, "off hand") then return "INVTYPE_WEAPONOFFHAND" end
  if string.find(s, "ranged") or string.find(s, "bow") or string.find(s, "gun")
    or string.find(s, "crossbow") or string.find(s, "wand") or string.find(s, "relic") then
    return "INVTYPE_RANGED"
  end
  if string.find(s, "head") then return "INVTYPE_HEAD" end
  if string.find(s, "neck") then return "INVTYPE_NECK" end
  if string.find(s, "shoulder") then return "INVTYPE_SHOULDER" end
  if string.find(s, "back") or string.find(s, "cloak") then return "INVTYPE_CLOAK" end
  if string.find(s, "chest") or string.find(s, "robe") then return "INVTYPE_CHEST" end
  if string.find(s, "wrist") then return "INVTYPE_WRIST" end
  if string.find(s, "hands") or string.find(s, "gloves") then return "INVTYPE_HANDS" end
  if string.find(s, "waist") or string.find(s, "belt") then return "INVTYPE_WAIST" end
  if string.find(s, "legs") then return "INVTYPE_LEGS" end
  if string.find(s, "feet") or string.find(s, "boots") then return "INVTYPE_FEET" end
  if string.find(s, "finger") or string.find(s, "ring") then return "INVTYPE_FINGER" end
  if string.find(s, "trinket") then return "INVTYPE_TRINKET" end
  if string.find(s, "shield") then return "INVTYPE_SHIELD" end
  if string.find(s, "tabard") then return "INVTYPE_TABARD" end
  if string.find(s, "held") or string.find(s, "holdable") then return "INVTYPE_HOLDABLE" end
  if string.find(s, "weapon") then return "INVTYPE_WEAPON" end
  return nil
end

local function parseLink(link)
  local cached = parseCache[link]
  if cached then return cached end
  local tip = getScanner()
  tip:ClearLines()
  tip:SetHyperlink(link)
  local numLines = tip:NumLines() or 0
  local stats = {}
  local dps = 0
  local line2 = nil
  local line3 = nil
  for i = 2, numLines do
    local text = scannerLineText(i)
    if text then
      if i == 2 then line2 = text end
      if i == 3 then line3 = text end
      local lower = string.lower(text)
      local dpsText = string.match(lower, "%(([%d%.]+) dps%)")
      if dpsText then dps = tonumber(dpsText) or dps end
      local key, amount = parseLine(text)
      if key and amount then
        stats[key] = (stats[key] or 0) + amount
      end
    end
  end
  local invType = nil
  local function takeInvType(loc)
    if type(loc) == "string" and string.find(loc, "^INVTYPE_") then invType = loc end
  end
  if C_Item and C_Item.GetItemInfo then
    local ok, loc = pcall(function() return select(9, C_Item.GetItemInfo(link)) end)
    if ok then takeInvType(loc) end
  end
  if not invType and C_Item and C_Item.GetItemInfoInstant then
    local ok, _id, _type, loc4, loc5 = pcall(C_Item.GetItemInfoInstant, link)
    if ok then takeInvType(loc4) takeInvType(loc5) end
  end
  if not invType and C_Item and C_Item.GetItemEquipLoc then
    local ok, loc = pcall(C_Item.GetItemEquipLoc, link)
    if ok then takeInvType(loc) end
  end
  if not invType then invType = invTypeFromLine2(line2) or invTypeFromLine2(line3) end
  local parsed = { stats = stats, dps = dps, numLines = numLines, invType = invType }
  if parseCacheCount >= CACHE_LIMIT then
    for k in pairs(parseCache) do parseCache[k] = nil end
    parseCacheCount = 0
  end
  parseCache[link] = parsed
  parseCacheCount = parseCacheCount + 1
  return parsed
end

-- =====================================================================
-- 4. Equipped comparison (first slot only for finger/trinket)
-- =====================================================================

local SLOT_BY_INVTYPE = {
  INVTYPE_HEAD = 1, INVTYPE_NECK = 2, INVTYPE_SHOULDER = 3,
  INVTYPE_CLOAK = 15, INVTYPE_BACK = 15,
  INVTYPE_CHEST = 5, INVTYPE_ROBE = 5,
  INVTYPE_WRIST = 9, INVTYPE_HANDS = 10, INVTYPE_WAIST = 6,
  INVTYPE_LEGS = 7, INVTYPE_FEET = 8,
  INVTYPE_FINGER = 11, INVTYPE_TRINKET = 13,
  INVTYPE_WEAPONMAINHAND = 16, INVTYPE_WEAPON = 16, INVTYPE_2HWEAPON = 16,
  INVTYPE_MAINHAND = 16,
  INVTYPE_WEAPONOFFHAND = 17, INVTYPE_OFFHAND = 17, INVTYPE_SHIELD = 17,
  INVTYPE_HOLDABLE = 17,
  INVTYPE_RANGED = 18, INVTYPE_RELIC = 18, INVTYPE_THROWN = 18,
  INVTYPE_TABARD = 19,
  -- INVTYPE_AMMO intentionally absent: never compared.
}

local EMPTY_PARSED = { stats = {}, dps = 0, numLines = 0, invType = nil }

local function equippedParsed(candidateLink, candidate)
  local slot = nil
  if candidate and candidate.invType then
    slot = SLOT_BY_INVTYPE[candidate.invType]
  end
  if not slot then return EMPTY_PARSED end
  local eqLink = GetInventoryItemLink("player", slot)
  if not eqLink then return EMPTY_PARSED end
  if eqLink == candidateLink then return candidate end
  return parseLink(eqLink)
end

-- =====================================================================
-- 5. Derived conversions (no talents). Recomputed per tooltip.
-- =====================================================================

local function statOf(stats, key)
  return stats[key] or 0
end

local function derive(parsed, class, level)
  local s = parsed.stats or {}
  local str = statOf(s, "STR")
  local agi = statOf(s, "AGI")
  local def = statOf(s, "DEFENSE")
  local spi = statOf(s, "SPI")
  local d = {}
  d.STR = str
  d.AGI = agi
  d.STA = statOf(s, "STA")
  d.INT = statOf(s, "INT")
  d.SPI = spi
  d.DEFENSE = def
  d.HITPCT = statOf(s, "HITPCT")
  d.CRITPCT = statOf(s, "CRITPCT")
  d.DODGEPCT = statOf(s, "DODGEPCT")
  d.PARRYPCT = statOf(s, "PARRYPCT")
  d.BLOCKPCT = statOf(s, "BLOCKPCT")
  d.SPELLHITPCT = statOf(s, "SPELLHITPCT")
  d.SPELLCRITPCT = statOf(s, "SPELLCRITPCT")
  d.SPELLDMG = statOf(s, "SPELLDMG")
  d.MP5FLAT = statOf(s, "MP5")
  d.APFLAT = statOf(s, "AP")
  d.DPS = parsed.dps or 0
  -- Derived parts.
  d.apFromStr = str * (AP_PER_STR[class] or 0)
  d.AP = d.apFromStr + d.APFLAT
  d.rapFromAgi = agi * (RAP_PER_AGI[class] or 0)
  d.armorFromAgi = agi * ARMOR_PER_AGI
  d.ARMOR = statOf(s, "ARMOR") + d.armorFromAgi
  d.critFromAgi = agi * critPerAgi(class, level)
  d.dodgeFromAgi = agi * dodgePerAgi(class, level)
  local defPct = def * DEFENSE_PER_POINT
  d.defPct = defPct
  d.dodgeTotal = d.dodgeFromAgi + defPct + d.DODGEPCT
  d.parryTotal = defPct + d.PARRYPCT
  d.blockPctTotal = defPct + d.BLOCKPCT -- no strength-to-block-chance rate
  d.missFromDef = defPct
  d.critAvoidFromDef = defPct
  d.avoidanceDefOnly = defPct * 4
  d.avoidanceTotal = d.dodgeTotal + d.parryTotal + d.blockPctTotal + d.missFromDef
  d.HP = d.STA * HP_PER_STA
  d.MANA = d.INT * MANA_PER_INT
  d.spellCritFromInt = d.INT * spellCritPerInt(class, level)
  d.mp5FromSpi = spi * mp5PerSpi(class, spi)
  d.MP5 = d.MP5FLAT + d.mp5FromSpi
  d.hp5FromSpi = spi * hp5PerSpi(class, spi)
  d.HP5 = d.hp5FromSpi
  d.BLOCKVALUE = statOf(s, "BLOCKVALUE") + str * (BLOCK_VALUE_PER_STR[class] or 0)
  if d.ARMOR > 0 then
    d.armorDR = d.ARMOR / (d.ARMOR + ARMOR_DR_K1 * level + ARMOR_DR_K2) * 100
  else
    d.armorDR = 0
  end
  return d
end

-- =====================================================================
-- 6. Formatting helpers
-- =====================================================================

local EPS = 0.0001
local DELTA_POS = "ff00ff00"
local DELTA_NEG = "ffff0000"
local DELTA_ZERO = "ff808080"

local function isZero(v)
  return math.abs(v or 0) < EPS
end

local function deltaColor(delta)
  if delta > EPS then return DELTA_POS end
  if delta < -EPS then return DELTA_NEG end
  return DELTA_ZERO
end

-- kind: "int" | "pct" | "float" | "dps"
local function formatValue(total, delta, kind, totalColor)
  local totalText, deltaText
  if kind == "pct" then
    totalText = string.format("%.2f%%", total)
    local sign = ""
    if delta > EPS then sign = "+" elseif delta < -EPS then sign = "-" end
    deltaText = string.format("(%s%.2f%%)", sign, math.abs(delta))
  elseif kind == "float" or kind == "dps" then
    if kind == "dps" and math.abs(total - math.floor(total + 0.5)) < EPS then
      totalText = string.format("%d", math.floor(total + 0.5))
    else
      totalText = string.format("%.1f", total)
    end
    local sign = ""
    if delta > EPS then sign = "+" elseif delta < -EPS then sign = "-" end
    if kind == "dps" and math.abs(math.abs(delta) - math.floor(math.abs(delta) + 0.5)) < EPS then
      deltaText = string.format("(%s%d)", sign, math.floor(math.abs(delta) + 0.5))
    else
      deltaText = string.format("(%s%.1f)", sign, math.abs(delta))
    end
  else
    local t = math.floor(total + 0.5)
    local dd = math.floor(delta + 0.5)
    totalText = string.format("%d", t)
    local signText = ""
    if dd > 0 then signText = "+" elseif dd < 0 then signText = "-" end
    deltaText = string.format("(%s%d)", signText, math.abs(dd))
  end
  if totalColor then
    local tc = totalColor
    if isZero(total) then tc = DELTA_ZERO end
    return "|c" .. tc .. totalText .. "|r |c" .. deltaColor(delta) .. deltaText .. "|r"
  end
  return totalText .. " |c" .. deltaColor(delta) .. deltaText .. "|r"
end

-- Trimmed 2dp percent for inline appends: 0.80 -> 0.8, 0.04 -> 0.04.
local function fmtPct2(v)
  local s = string.format("%.2f", v)
  s = string.gsub(s, "0+$", "")
  s = string.gsub(s, "%.$", "")
  if s == "" or s == "-" then s = "0" end
  return s
end

-- =====================================================================
-- 7. Inline rewrites on the displayed tooltip (lines 2..clean count)
-- =====================================================================

local function inlineAppend(key, amount, class, level)
  if key == "STR" then
    local ap = amount * (AP_PER_STR[class] or 0)
    if not isZero(ap) then return string.format(" (+%d AP)", math.floor(ap + 0.5)) end
  elseif key == "AGI" then
    local crit = amount * critPerAgi(class, level)
    local dodge = amount * dodgePerAgi(class, level)
    local parts = {}
    if math.abs(crit) >= 0.005 then
      parts[#parts + 1] = string.format("+%s%% Crit", fmtPct2(crit))
    end
    if math.abs(dodge) >= 0.005 then
      parts[#parts + 1] = string.format("+%s%% Dodge", fmtPct2(dodge))
    end
    if #parts > 0 then return " (" .. table.concat(parts, ", ") .. ")" end
  elseif key == "STA" then
    return string.format(" (+%d HP)", amount * HP_PER_STA)
  elseif key == "INT" then
    local mana = amount * MANA_PER_INT
    local sc = amount * spellCritPerInt(class, level)
    if math.abs(sc) >= 0.005 then
      return string.format(" (+%d Mana, +%s%% Spell Crit)", mana, fmtPct2(sc))
    end
    return string.format(" (+%d Mana)", mana)
  elseif key == "SPI" then
    local mp5 = amount * mp5PerSpi(class, amount)
    if not isZero(mp5) then return string.format(" (+%.1f MP5)", mp5) end
  elseif key == "DEFENSE" then
    local pct = amount * DEFENSE_PER_POINT
    return string.format(" (+%s%% Dodge, Parry, Block, Miss, Crit Avoid)", fmtPct2(pct))
  end
  return nil
end

local function applyInline(tooltip, cleanNumLines, class, level)
  local tipName = tooltip:GetName()
  if not tipName then return end
  local shown = tooltip:NumLines() or 0
  local last = math.min(shown, cleanNumLines)
  for i = 2, last do
    local fs = _G[tipName .. "TextLeft" .. i]
    if fs and fs.GetText and fs.SetText then
      local text = fs:GetText()
      if text and not string.find(text, " (+", 1, true) then
        local key, amount = parseLine(text)
        if key and amount then
          local suffix = inlineAppend(key, amount, class, level)
          if suffix then fs:SetText(text .. suffix) end
        end
      end
    end
  end
end

-- =====================================================================
-- 8. Summary block (GameTooltip only)
--    Nested rows show the derived part attributed to their source stat
--    (AP/MP5 rows show the total, flat included, so flat-only items
--    still appear). Crit and dodge are nested-only plus plain flat rows.
-- =====================================================================

local COL = {
  STR = "ffff5555", AGI = "ff55ff55", STA = "ffffaa33",
  INT = "ff5599ff", SPI = "ffff99ff", ARMOR = "ffc0c0c0",
  DEFENSE = "ffffd040", HIT = "ffff8040", SPELL = "ff8080ff",
  HP = "ffffaa33", MANA = "ff5599ff",
}
local RES_COL = {
  RES_FIRE = "ffff6600", RES_FROST = "ff66ccff", RES_NATURE = "ff55ff55",
  RES_SHADOW = "ffaa66ff", RES_ARCANE = "ffff66ff", RES_HOLY = "ffffe080",
}
local RES_LABEL = {
  RES_FIRE = "Fire Resistance", RES_FROST = "Frost Resistance",
  RES_NATURE = "Nature Resistance", RES_SHADOW = "Shadow Resistance",
  RES_ARCANE = "Arcane Resistance", RES_HOLY = "Holy Resistance",
}

local function addRow(rows, state, label, candVal, eqVal, kind, color)
  candVal = candVal or 0
  eqVal = eqVal or 0
  local delta = candVal - eqVal
  if isZero(candVal) and isZero(delta) then return end
  if not isZero(delta) then state.anyDelta = true end
  rows[#rows + 1] = {
    label = label,
    right = formatValue(candVal, delta, kind, color),
  }
end

local function addSummary(tooltip, candidateLink, candParsed, class, level)
  local eqParsed = equippedParsed(candidateLink, candParsed)
  local c = derive(candParsed, class, level)
  local e = derive(eqParsed, class, level)
  local cs = candParsed.stats or {}
  local es = eqParsed.stats or {}
  local rows = {}
  local state = { anyDelta = false }

  addRow(rows, state, "Strength", c.STR, e.STR, "int", COL.STR)
  local apLabel = "  Attack Power"
  if not isZero(c.apFromStr) or not isZero(e.apFromStr) then
    apLabel = "  Attack Power (Strength)"
  end
  addRow(rows, state, apLabel, c.AP, e.AP, "int", COL.STR)

  addRow(rows, state, "Agility", c.AGI, e.AGI, "int", COL.AGI)
  addRow(rows, state, "  Crit Chance (Agility)", c.critFromAgi, e.critFromAgi, "pct", COL.AGI)
  addRow(rows, state, "  Dodge (Agility)", c.dodgeFromAgi, e.dodgeFromAgi, "pct", COL.AGI)
  if class == "HUNTER" or class == "ROGUE" then
    addRow(rows, state, "  Ranged AP (Agility)", c.rapFromAgi, e.rapFromAgi, "int", COL.AGI)
  end

  addRow(rows, state, "Stamina", c.STA, e.STA, "int", COL.STA)
  addRow(rows, state, "  Health (Stamina)", c.HP, e.HP, "int", COL.HP)

  addRow(rows, state, "Intellect", c.INT, e.INT, "int", COL.INT)
  addRow(rows, state, "  Spell Crit (Intellect)", c.spellCritFromInt, e.spellCritFromInt, "pct", COL.INT)
  addRow(rows, state, "  Mana (Intellect)", c.MANA, e.MANA, "int", COL.MANA)

  addRow(rows, state, "Spirit", c.SPI, e.SPI, "int", COL.SPI)
  local mp5Label = "  MP5"
  if not isZero(c.SPI) or not isZero(e.SPI) then mp5Label = "  MP5 (Spirit)" end
  addRow(rows, state, mp5Label, c.MP5, e.MP5, "float", COL.SPI)
  addRow(rows, state, "  HP5 (Spirit)", c.HP5, e.HP5, "float", COL.SPI)

  addRow(rows, state, "Armor", c.ARMOR, e.ARMOR, "int", COL.ARMOR)
  addRow(rows, state, "  Damage Reduction (Armor)", c.armorDR, e.armorDR, "pct", COL.ARMOR)

  addRow(rows, state, "Defense", c.DEFENSE, e.DEFENSE, "int", COL.DEFENSE)
  addRow(rows, state, "  Avoidance (Defense)", c.avoidanceDefOnly, e.avoidanceDefOnly, "pct", COL.DEFENSE)
  addRow(rows, state, "  Crit Avoid (Defense)", c.critAvoidFromDef, e.critAvoidFromDef, "pct", COL.DEFENSE)
  local avoidLabel = "Avoidance"
  local avoidParts = {}
  if not isZero(c.dodgeFromAgi) or not isZero(e.dodgeFromAgi) then avoidParts[#avoidParts + 1] = "Agility" end
  if not isZero(c.defPct) or not isZero(e.defPct) then avoidParts[#avoidParts + 1] = "Defense" end
  if #avoidParts > 0 then avoidLabel = "Avoidance (" .. table.concat(avoidParts, "+") .. ")" end
  addRow(rows, state, avoidLabel, c.avoidanceTotal, e.avoidanceTotal, "pct", COL.DEFENSE)

  addRow(rows, state, "Hit Chance", c.HITPCT, e.HITPCT, "pct", COL.HIT)
  addRow(rows, state, "Crit Chance", c.CRITPCT, e.CRITPCT, "pct", COL.HIT)
  addRow(rows, state, "Dodge", c.DODGEPCT, e.DODGEPCT, "pct", COL.AGI)
  addRow(rows, state, "Parry", c.PARRYPCT, e.PARRYPCT, "pct", COL.DEFENSE)
  addRow(rows, state, "Block", c.BLOCKPCT, e.BLOCKPCT, "pct", COL.DEFENSE)
  addRow(rows, state, "Block Value", c.BLOCKVALUE, e.BLOCKVALUE, "int", COL.DEFENSE)

  addRow(rows, state, "Spell Damage/Healing", c.SPELLDMG, e.SPELLDMG, "int", COL.SPELL)
  addRow(rows, state, "Spell Hit", c.SPELLHITPCT, e.SPELLHITPCT, "pct", COL.SPELL)
  addRow(rows, state, "Spell Crit", c.SPELLCRITPCT, e.SPELLCRITPCT, "pct", COL.SPELL)

  if not isZero(c.DPS) or not isZero(e.DPS) then
    addRow(rows, state, "DPS", c.DPS, e.DPS, "dps", COL.HIT)
  end

  for i = 1, #SCHOOLS do
    local key = "RES_" .. string.upper(SCHOOLS[i])
    addRow(rows, state, RES_LABEL[key], statOf(cs, key), statOf(es, key), "int", RES_COL[key])
  end

  if not state.anyDelta then return end
  tooltip:AddLine(" ")
  tooltip:AddLine("|cffFFFF00\206\163 SworkStats|r", 1, 1, 1)
  for i = 1, #rows do
    tooltip:AddDoubleLine(rows[i].label, rows[i].right, 1, 1, 1, 1, 1, 1)
  end
end

-- =====================================================================
-- 9. Tooltip handler and hooks
-- =====================================================================

local function isHyperlink(s)
  return type(s) == "string"
    and (string.find(s, "|Hitem:", 1, true) ~= nil or string.sub(s, 1, 5) == "item:")
end

local function tooltipItemLink(tooltip, tooltipData)
  -- TooltipUtil first: on Forever, GameTooltip:GetItem() can return the item
  -- name in the link slot at post-call time. GetDisplayedItem gives a real
  -- hyperlink there (RatingBuster relies on it). Accept hyperlinks only.
  if TooltipUtil and TooltipUtil.GetDisplayedItem then
    local ok, _name, link = pcall(TooltipUtil.GetDisplayedItem, tooltip)
    if ok and isHyperlink(link) then return link end
  end
  if tooltipData and isHyperlink(tooltipData.hyperlink) then return tooltipData.hyperlink end
  if tooltip.GetItem then
    local ok, _name, link = pcall(tooltip.GetItem, tooltip)
    if ok and isHyperlink(link) then return link end
  end
  return nil
end

-- Hide the client's native "If you replace this item..." comparison block on
-- shopping tooltips. It duplicates the SworkStats summary.
local function hideNativeComparison(tooltip)
  local tipName = tooltip:GetName()
  if not tipName then return end
  local shown = tooltip:NumLines() or 0
  local startIdx = nil
  for i = 2, shown do
    local fs = _G[tipName .. "TextLeft" .. i]
    local text = fs and fs.GetText and fs:GetText()
    if text then
      local clean = string.gsub(text, "|c%x%x%x%x%x%x%x%x", "")
      clean = string.gsub(clean, "|r", "")
      if string.find(clean, "If you replace this item", 1, true)
        or string.find(clean, "stat changes will occur", 1, true) then
        startIdx = i
        break
      end
    end
  end
  if not startIdx then return end
  for i = startIdx, shown do
    local left = _G[tipName .. "TextLeft" .. i]
    local right = _G[tipName .. "TextRight" .. i]
    if left then left:SetText("") left:Hide() end
    if right then right:SetText("") right:Hide() end
  end
end

local pendingCompareHide = {}

-- The native comparison block may only appear after the post-call. Re-hide
-- it on the next frame via a one-shot OnUpdate check per refresh.
local function ensureCompareHook(tooltip)
  if tooltip.SworkCompareHooked then return end
  tooltip.SworkCompareHooked = true
  tooltip:HookScript("OnUpdate", function(self)
    if pendingCompareHide[self] then
      pendingCompareHide[self] = nil
      hideNativeComparison(self)
      if self.Show then self:Show() end
    end
  end)
end

local function processTooltipItem(tooltip, tooltipData)
  if not enabled or not tooltip then return end
  local name = tooltip:GetName()
  if name == "SworkStatsScanner" then return end
  if tooltip.IsForbidden then
    local ok, forbidden = pcall(tooltip.IsForbidden, tooltip)
    if ok and forbidden then return end
  end
  local link = tooltipItemLink(tooltip, tooltipData)
  if not link then return end
  local level = UnitLevel("player") or 60
  local _playerName, class = UnitClass("player")
  class = class or ""
  local parsed = parseLink(link)
  if not parsed or (parsed.numLines or 0) < 2 then return end
  applyInline(tooltip, parsed.numLines, class, level)
  if name == "ShoppingTooltip1" or name == "ShoppingTooltip2"
    or name == "ItemRefShoppingTooltip1" or name == "ItemRefShoppingTooltip2" then
    hideNativeComparison(tooltip)
    pendingCompareHide[tooltip] = true
    ensureCompareHook(tooltip)
  end
  if name == "GameTooltip" then
    addSummary(tooltip, link, parsed, class, level)
  end
  -- Forever's processor re-applies lines after post-calls, wiping fontstring
  -- edits made here. Show() forces the layout now so rewrites and appended
  -- lines stick (RatingBuster's fontstring path does the same).
  if tooltip.Show then tooltip:Show() end
end

local processing = {}
local function onTooltipItem(tooltip, tooltipData)
  if not tooltip or processing[tooltip] then return end
  processing[tooltip] = true
  local ok, err = pcall(processTooltipItem, tooltip, tooltipData)
  processing[tooltip] = nil
  if not ok then error(err) end
end

local function registerHooks()
  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall
    and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, onTooltipItem)
    return
  end
  local names = {
    "GameTooltip", "ShoppingTooltip1", "ShoppingTooltip2",
    "ItemRefTooltip", "ItemRefShoppingTooltip1", "ItemRefShoppingTooltip2",
  }
  for i = 1, #names do
    local frame = _G[names[i]]
    if frame and frame.HookScript then
      frame:HookScript("OnTooltipSetItem", onTooltipItem)
    end
  end
end
registerHooks()

-- =====================================================================
-- 10. Slash command: /ss toggle (runtime only, never saved)
-- =====================================================================

SLASH_SWORKSTATS1 = "/ss"
SlashCmdList["SWORKSTATS"] = function(msg)
  local cmd = string.lower((string.gsub(tostring(msg or ""), "^%s+", "")))
  cmd = string.gsub(cmd, "%s+$", "")
  if cmd == "toggle" then
    enabled = not enabled
    print("|cffFFFF00SworkStats:|r " .. (enabled and "on" or "off"))
  else
    print("|cffFFFF00SworkStats:|r " .. (enabled and "on" or "off")
      .. " - use /ss toggle to switch.")
  end
end
