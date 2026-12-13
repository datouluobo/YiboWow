-- GENERATED FILE — DO NOT EDIT.
-- Source: YiboMounts/_NonRelease/Data/forever-mounts.json
-- Generator: YiboMounts/_NonRelease/Tools/generate_forever_catalog.py
-- ATT commit: 715ebd74ac58b852ee6fe3d1162e8c69843ad45a (MIT License, Copyright (c) 2026 AllTheThings WoW Addon)
-- wago.tools build: 1.60.1.71346
-- Generated: 2026-12-13
-- Facts (IDs, zones, NPCs, reputation, cost) derived from ATT; display text is YiboMounts' own.
-- MIT License
--
-- Copyright (c) 2026 AllTheThings WoW Addon
--
-- Permission is hereby granted, free of charge, to any person obtaining a copy
-- of this software and associated documentation files (the "Software"), to deal
-- in the Software without restriction, including without limitation the rights
-- to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
-- copies of the Software, and to permit persons to whom the Software is
-- furnished to do so, subject to the following conditions:
--
-- The above copyright notice and this permission notice shall be included in all
-- copies or substantial portions of the Software.
--
-- THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
-- IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
-- FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
-- AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
-- LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
-- OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
-- SOFTWARE.
local _, NS = ...

NS.Data = {
  schemaVersion = 1,
  catalogVersion = "forever-0.2.0",
  mounts = {
    ["forever-458"] = {
      status = "unverified",
      ids = {
        mountJournalID = 6,
        itemIDs = {
          875,
          5656,
          16338,
        },
      },
      identity = {
        names = {
          enUS = "Brown Horse",
          zhCN = "棕马",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1414,
              labels = {
                enUS = "卡利姆多",
                zhCN = "卡利姆多",
              },
            },
            {
              kind = "zone",
              refID = 1445,
              labels = {
                enUS = "尘泥沼泽",
                zhCN = "尘泥沼泽",
              },
            },
            {
              kind = "npc",
              refID = 4885,
              labels = {
                enUS = "Gregor MacVince",
                zhCN = "Gregor MacVince",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 72,
              standing = "EXALTED",
              factionName = {
                enUS = "暴风城",
                zhCN = "暴风城",
              },
            },
          },
          npc = {
            id = 4885,
            nameEn = "Gregor MacVince",
            nameZh = nil,
            titleEn = "Horse Breeder",
            nameZhGap = true,
            locations = {
              1414,
              1445,
            },
            faction = "alliance",
            reputationFactionID = 72,
          },
          restrictions = {
            side = 2,
            lvl = 40,
          },
          markers = {},
          itemID = 5656,
        },
        {
          sourceID = "att-2",
          type = "reputation_vendor",
          priority = 98,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1415,
              labels = {
                enUS = "东部王国",
                zhCN = "东部王国",
              },
            },
            {
              kind = "zone",
              refID = 1429,
              labels = {
                enUS = "艾尔文森林",
                zhCN = "艾尔文森林",
              },
            },
            {
              kind = "npc",
              refID = 384,
              labels = {
                enUS = "Katie Hunter",
                zhCN = "Katie Hunter",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 72,
              standing = "EXALTED",
              factionName = {
                enUS = "暴风城",
                zhCN = "暴风城",
              },
            },
          },
          npc = {
            id = 384,
            nameEn = "Katie Hunter",
            nameZh = nil,
            titleEn = "Horse Breeder",
            nameZhGap = true,
            locations = {
              1415,
              1429,
            },
            faction = "alliance",
            reputationFactionID = 72,
          },
          restrictions = {
            side = 2,
            lvl = 40,
          },
          markers = {},
          itemID = 5656,
        },
        {
          sourceID = "att-3",
          type = "reputation_vendor",
          priority = 97,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1415,
              labels = {
                enUS = "东部王国",
                zhCN = "东部王国",
              },
            },
            {
              kind = "zone",
              refID = 1424,
              labels = {
                enUS = "希尔斯布莱德丘陵",
                zhCN = "希尔斯布莱德丘陵",
              },
            },
            {
              kind = "npc",
              refID = 2357,
              labels = {
                enUS = "Merideth Carlson",
                zhCN = "Merideth Carlson",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 72,
              standing = "EXALTED",
              factionName = {
                enUS = "暴风城",
                zhCN = "暴风城",
              },
            },
          },
          npc = {
            id = 2357,
            nameEn = "Merideth Carlson",
            nameZh = nil,
            titleEn = "Horse Breeder",
            nameZhGap = true,
            locations = {
              1415,
              1424,
            },
            faction = "alliance",
            reputationFactionID = 72,
          },
          restrictions = {
            side = 2,
            lvl = 40,
          },
          markers = {},
          itemID = 5656,
        },
        {
          sourceID = "att-4",
          type = "reputation_vendor",
          priority = 96,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1415,
              labels = {
                enUS = "东部王国",
                zhCN = "东部王国",
              },
            },
            {
              kind = "zone",
              refID = 1437,
              labels = {
                enUS = "湿地",
                zhCN = "湿地",
              },
            },
            {
              kind = "npc",
              refID = 1460,
              labels = {
                enUS = "Unger Statforth",
                zhCN = "Unger Statforth",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 72,
              standing = "EXALTED",
              factionName = {
                enUS = "暴风城",
                zhCN = "暴风城",
              },
            },
          },
          npc = {
            id = 1460,
            nameEn = "Unger Statforth",
            nameZh = nil,
            titleEn = "Horse Breeder",
            nameZhGap = true,
            locations = {
              1415,
              1437,
            },
            faction = "alliance",
            reputationFactionID = 72,
          },
          restrictions = {
            side = 2,
            lvl = 40,
          },
          markers = {},
          itemID = 5656,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-470"] = {
      status = "unverified",
      ids = {
        mountJournalID = 9,
        itemIDs = {
          2411,
        },
      },
      identity = {
        names = {
          enUS = "Black Stallion",
          zhCN = "黑马",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1415,
              labels = {
                enUS = "东部王国",
                zhCN = "东部王国",
              },
            },
            {
              kind = "zone",
              refID = 1437,
              labels = {
                enUS = "湿地",
                zhCN = "湿地",
              },
            },
            {
              kind = "npc",
              refID = 1460,
              labels = {
                enUS = "Unger Statforth",
                zhCN = "Unger Statforth",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 72,
              standing = "EXALTED",
              factionName = {
                enUS = "暴风城",
                zhCN = "暴风城",
              },
            },
          },
          npc = {
            id = 1460,
            nameEn = "Unger Statforth",
            nameZh = nil,
            titleEn = "Horse Breeder",
            nameZhGap = true,
            locations = {
              1415,
              1437,
            },
            faction = "alliance",
            reputationFactionID = 72,
          },
          restrictions = {
            side = 2,
            lvl = 40,
          },
          markers = {},
          itemID = 2411,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-472"] = {
      status = "unverified",
      ids = {
        mountJournalID = 11,
        itemIDs = {
          2414,
        },
      },
      identity = {
        names = {
          enUS = "Pinto Horse",
          zhCN = "杂色马",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1414,
              labels = {
                enUS = "卡利姆多",
                zhCN = "卡利姆多",
              },
            },
            {
              kind = "zone",
              refID = 1445,
              labels = {
                enUS = "尘泥沼泽",
                zhCN = "尘泥沼泽",
              },
            },
            {
              kind = "npc",
              refID = 4885,
              labels = {
                enUS = "Gregor MacVince",
                zhCN = "Gregor MacVince",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 72,
              standing = "EXALTED",
              factionName = {
                enUS = "暴风城",
                zhCN = "暴风城",
              },
            },
          },
          npc = {
            id = 4885,
            nameEn = "Gregor MacVince",
            nameZh = nil,
            titleEn = "Horse Breeder",
            nameZhGap = true,
            locations = {
              1414,
              1445,
            },
            faction = "alliance",
            reputationFactionID = 72,
          },
          restrictions = {
            side = 2,
            lvl = 40,
          },
          markers = {},
          itemID = 2414,
        },
        {
          sourceID = "att-2",
          type = "reputation_vendor",
          priority = 98,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1415,
              labels = {
                enUS = "东部王国",
                zhCN = "东部王国",
              },
            },
            {
              kind = "zone",
              refID = 1429,
              labels = {
                enUS = "艾尔文森林",
                zhCN = "艾尔文森林",
              },
            },
            {
              kind = "npc",
              refID = 384,
              labels = {
                enUS = "Katie Hunter",
                zhCN = "Katie Hunter",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 72,
              standing = "EXALTED",
              factionName = {
                enUS = "暴风城",
                zhCN = "暴风城",
              },
            },
          },
          npc = {
            id = 384,
            nameEn = "Katie Hunter",
            nameZh = nil,
            titleEn = "Horse Breeder",
            nameZhGap = true,
            locations = {
              1415,
              1429,
            },
            faction = "alliance",
            reputationFactionID = 72,
          },
          restrictions = {
            side = 2,
            lvl = 40,
          },
          markers = {},
          itemID = 2414,
        },
        {
          sourceID = "att-3",
          type = "reputation_vendor",
          priority = 97,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1415,
              labels = {
                enUS = "东部王国",
                zhCN = "东部王国",
              },
            },
            {
              kind = "zone",
              refID = 1424,
              labels = {
                enUS = "希尔斯布莱德丘陵",
                zhCN = "希尔斯布莱德丘陵",
              },
            },
            {
              kind = "npc",
              refID = 2357,
              labels = {
                enUS = "Merideth Carlson",
                zhCN = "Merideth Carlson",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 72,
              standing = "EXALTED",
              factionName = {
                enUS = "暴风城",
                zhCN = "暴风城",
              },
            },
          },
          npc = {
            id = 2357,
            nameEn = "Merideth Carlson",
            nameZh = nil,
            titleEn = "Horse Breeder",
            nameZhGap = true,
            locations = {
              1415,
              1424,
            },
            faction = "alliance",
            reputationFactionID = 72,
          },
          restrictions = {
            side = 2,
            lvl = 40,
          },
          markers = {},
          itemID = 2414,
        },
        {
          sourceID = "att-4",
          type = "reputation_vendor",
          priority = 96,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1415,
              labels = {
                enUS = "东部王国",
                zhCN = "东部王国",
              },
            },
            {
              kind = "zone",
              refID = 1437,
              labels = {
                enUS = "湿地",
                zhCN = "湿地",
              },
            },
            {
              kind = "npc",
              refID = 1460,
              labels = {
                enUS = "Unger Statforth",
                zhCN = "Unger Statforth",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 72,
              standing = "EXALTED",
              factionName = {
                enUS = "暴风城",
                zhCN = "暴风城",
              },
            },
          },
          npc = {
            id = 1460,
            nameEn = "Unger Statforth",
            nameZh = nil,
            titleEn = "Horse Breeder",
            nameZhGap = true,
            locations = {
              1415,
              1437,
            },
            faction = "alliance",
            reputationFactionID = 72,
          },
          restrictions = {
            side = 2,
            lvl = 40,
          },
          markers = {},
          itemID = 2414,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-578"] = {
      status = "unverified",
      ids = {
        mountJournalID = 12,
        itemIDs = {
          1041,
        },
      },
      identity = {
        names = {
          enUS = "Black Wolf",
          zhCN = "黑狼",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "horde",
          path = {
            {
              kind = "zone",
              refID = 1414,
              labels = {
                enUS = "卡利姆多",
                zhCN = "卡利姆多",
              },
            },
            {
              kind = "zone",
              refID = 1454,
              labels = {
                enUS = "奥格瑞玛",
                zhCN = "奥格瑞玛",
              },
            },
            {
              kind = "npc",
              refID = 3362,
              labels = {
                enUS = "Ogunaro Wolfrunner",
                zhCN = "Ogunaro Wolfrunner",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 76,
              standing = "EXALTED",
              factionName = {
                enUS = "奥格瑞玛",
                zhCN = "奥格瑞玛",
              },
            },
          },
          npc = {
            id = 3362,
            nameEn = "Ogunaro Wolfrunner",
            nameZh = nil,
            titleEn = "Kennel Master",
            nameZhGap = true,
            locations = {
              1414,
              1454,
            },
            faction = "horde",
            reputationFactionID = 76,
          },
          restrictions = {
            side = 1,
            lvl = 40,
          },
          markers = {
            awp = 16001,
          },
          itemID = 1041,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-580"] = {
      status = "unverified",
      ids = {
        mountJournalID = 14,
        itemIDs = {
          1132,
        },
      },
      identity = {
        names = {
          enUS = "Large Timber Wolf",
          zhCN = "大型森林狼",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "horde",
          path = {
            {
              kind = "zone",
              refID = 1414,
              labels = {
                enUS = "卡利姆多",
                zhCN = "卡利姆多",
              },
            },
            {
              kind = "zone",
              refID = 1454,
              labels = {
                enUS = "奥格瑞玛",
                zhCN = "奥格瑞玛",
              },
            },
            {
              kind = "npc",
              refID = 3362,
              labels = {
                enUS = "Ogunaro Wolfrunner",
                zhCN = "Ogunaro Wolfrunner",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 76,
              standing = "EXALTED",
              factionName = {
                enUS = "奥格瑞玛",
                zhCN = "奥格瑞玛",
              },
            },
          },
          npc = {
            id = 3362,
            nameEn = "Ogunaro Wolfrunner",
            nameZh = nil,
            titleEn = "Kennel Master",
            nameZhGap = true,
            locations = {
              1414,
              1454,
            },
            faction = "horde",
            reputationFactionID = 76,
          },
          restrictions = {
            side = 1,
            lvl = 40,
          },
          markers = {},
          itemID = 1132,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-5784"] = {
      status = "unverified",
      ids = {
        mountJournalID = 17,
      },
      identity = {
        names = {
          enUS = "Summon Felsteed",
          zhCN = "召唤地狱战马",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "class_reward",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "neutral",
          path = {
            {
              kind = "class",
              refID = 9,
              labels = {
                enUS = "术士",
                zhCN = "术士",
              },
            },
          },
          requirements = {},
          restrictions = {
            classes = {
              9,
            },
            lvl = 40,
          },
          markers = {},
        },
        {
          sourceID = "att-2",
          type = "quest",
          priority = 98,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "neutral",
          path = {
            {
              kind = "zone",
              refID = 1414,
              labels = {
                enUS = "卡利姆多",
                zhCN = "卡利姆多",
              },
            },
            {
              kind = "zone",
              refID = 1413,
              labels = {
                enUS = "贫瘠之地",
                zhCN = "贫瘠之地",
              },
            },
            {
              kind = "quest",
              refID = 4490,
              labels = {
                enUS = "Summon Felsteed (2/2)",
                zhCN = "Summon Felsteed (2/2)",
              },
            },
          },
          requirements = {
            questID = 4490,
          },
          restrictions = {
            classes = {
              9,
            },
          },
          markers = {},
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-6648"] = {
      status = "unverified",
      ids = {
        mountJournalID = 18,
        itemIDs = {
          5655,
        },
      },
      identity = {
        names = {
          enUS = "Chestnut Mare",
          zhCN = "栗色马",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1414,
              labels = {
                enUS = "卡利姆多",
                zhCN = "卡利姆多",
              },
            },
            {
              kind = "zone",
              refID = 1445,
              labels = {
                enUS = "尘泥沼泽",
                zhCN = "尘泥沼泽",
              },
            },
            {
              kind = "npc",
              refID = 4885,
              labels = {
                enUS = "Gregor MacVince",
                zhCN = "Gregor MacVince",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 72,
              standing = "EXALTED",
              factionName = {
                enUS = "暴风城",
                zhCN = "暴风城",
              },
            },
          },
          npc = {
            id = 4885,
            nameEn = "Gregor MacVince",
            nameZh = nil,
            titleEn = "Horse Breeder",
            nameZhGap = true,
            locations = {
              1414,
              1445,
            },
            faction = "alliance",
            reputationFactionID = 72,
          },
          restrictions = {
            side = 2,
            lvl = 40,
          },
          markers = {},
          itemID = 5655,
        },
        {
          sourceID = "att-2",
          type = "reputation_vendor",
          priority = 98,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1415,
              labels = {
                enUS = "东部王国",
                zhCN = "东部王国",
              },
            },
            {
              kind = "zone",
              refID = 1429,
              labels = {
                enUS = "艾尔文森林",
                zhCN = "艾尔文森林",
              },
            },
            {
              kind = "npc",
              refID = 384,
              labels = {
                enUS = "Katie Hunter",
                zhCN = "Katie Hunter",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 72,
              standing = "EXALTED",
              factionName = {
                enUS = "暴风城",
                zhCN = "暴风城",
              },
            },
          },
          npc = {
            id = 384,
            nameEn = "Katie Hunter",
            nameZh = nil,
            titleEn = "Horse Breeder",
            nameZhGap = true,
            locations = {
              1415,
              1429,
            },
            faction = "alliance",
            reputationFactionID = 72,
          },
          restrictions = {
            side = 2,
            lvl = 40,
          },
          markers = {},
          itemID = 5655,
        },
        {
          sourceID = "att-3",
          type = "reputation_vendor",
          priority = 97,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1415,
              labels = {
                enUS = "东部王国",
                zhCN = "东部王国",
              },
            },
            {
              kind = "zone",
              refID = 1424,
              labels = {
                enUS = "希尔斯布莱德丘陵",
                zhCN = "希尔斯布莱德丘陵",
              },
            },
            {
              kind = "npc",
              refID = 2357,
              labels = {
                enUS = "Merideth Carlson",
                zhCN = "Merideth Carlson",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 72,
              standing = "EXALTED",
              factionName = {
                enUS = "暴风城",
                zhCN = "暴风城",
              },
            },
          },
          npc = {
            id = 2357,
            nameEn = "Merideth Carlson",
            nameZh = nil,
            titleEn = "Horse Breeder",
            nameZhGap = true,
            locations = {
              1415,
              1424,
            },
            faction = "alliance",
            reputationFactionID = 72,
          },
          restrictions = {
            side = 2,
            lvl = 40,
          },
          markers = {},
          itemID = 5655,
        },
        {
          sourceID = "att-4",
          type = "reputation_vendor",
          priority = 96,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1415,
              labels = {
                enUS = "东部王国",
                zhCN = "东部王国",
              },
            },
            {
              kind = "zone",
              refID = 1437,
              labels = {
                enUS = "湿地",
                zhCN = "湿地",
              },
            },
            {
              kind = "npc",
              refID = 1460,
              labels = {
                enUS = "Unger Statforth",
                zhCN = "Unger Statforth",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 72,
              standing = "EXALTED",
              factionName = {
                enUS = "暴风城",
                zhCN = "暴风城",
              },
            },
          },
          npc = {
            id = 1460,
            nameEn = "Unger Statforth",
            nameZh = nil,
            titleEn = "Horse Breeder",
            nameZhGap = true,
            locations = {
              1415,
              1437,
            },
            faction = "alliance",
            reputationFactionID = 72,
          },
          restrictions = {
            side = 2,
            lvl = 40,
          },
          markers = {},
          itemID = 5655,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-6653"] = {
      status = "unverified",
      ids = {
        mountJournalID = 19,
        itemIDs = {
          5665,
        },
      },
      identity = {
        names = {
          enUS = "Dire Wolf",
          zhCN = "恐狼",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "horde",
          path = {
            {
              kind = "zone",
              refID = 1414,
              labels = {
                enUS = "卡利姆多",
                zhCN = "卡利姆多",
              },
            },
            {
              kind = "zone",
              refID = 1454,
              labels = {
                enUS = "奥格瑞玛",
                zhCN = "奥格瑞玛",
              },
            },
            {
              kind = "npc",
              refID = 3362,
              labels = {
                enUS = "Ogunaro Wolfrunner",
                zhCN = "Ogunaro Wolfrunner",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 76,
              standing = "EXALTED",
              factionName = {
                enUS = "奥格瑞玛",
                zhCN = "奥格瑞玛",
              },
            },
          },
          npc = {
            id = 3362,
            nameEn = "Ogunaro Wolfrunner",
            nameZh = nil,
            titleEn = "Kennel Master",
            nameZhGap = true,
            locations = {
              1414,
              1454,
            },
            faction = "horde",
            reputationFactionID = 76,
          },
          restrictions = {
            side = 1,
            lvl = 40,
          },
          markers = {},
          itemID = 5665,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-6654"] = {
      status = "unverified",
      ids = {
        mountJournalID = 20,
        itemIDs = {
          5668,
          16343,
        },
      },
      identity = {
        names = {
          enUS = "Brown Wolf",
          zhCN = "棕狼",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "horde",
          path = {
            {
              kind = "zone",
              refID = 1414,
              labels = {
                enUS = "卡利姆多",
                zhCN = "卡利姆多",
              },
            },
            {
              kind = "zone",
              refID = 1454,
              labels = {
                enUS = "奥格瑞玛",
                zhCN = "奥格瑞玛",
              },
            },
            {
              kind = "npc",
              refID = 3362,
              labels = {
                enUS = "Ogunaro Wolfrunner",
                zhCN = "Ogunaro Wolfrunner",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 76,
              standing = "EXALTED",
              factionName = {
                enUS = "奥格瑞玛",
                zhCN = "奥格瑞玛",
              },
            },
          },
          npc = {
            id = 3362,
            nameEn = "Ogunaro Wolfrunner",
            nameZh = nil,
            titleEn = "Kennel Master",
            nameZhGap = true,
            locations = {
              1414,
              1454,
            },
            faction = "horde",
            reputationFactionID = 76,
          },
          restrictions = {
            side = 1,
            lvl = 40,
          },
          markers = {},
          itemID = 5668,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-6777"] = {
      status = "unverified",
      ids = {
        mountJournalID = 21,
        itemIDs = {
          5864,
        },
      },
      identity = {
        names = {
          enUS = "Gray Ram",
          zhCN = "灰山羊",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1415,
              labels = {
                enUS = "东部王国",
                zhCN = "东部王国",
              },
            },
            {
              kind = "zone",
              refID = 1426,
              labels = {
                enUS = "丹莫罗",
                zhCN = "丹莫罗",
              },
            },
            {
              kind = "npc",
              refID = 1261,
              labels = {
                enUS = "Veron Amberstill",
                zhCN = "Veron Amberstill",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 47,
              standing = "EXALTED",
              factionName = {
                enUS = "铁炉堡",
                zhCN = "铁炉堡",
              },
            },
          },
          npc = {
            id = 1261,
            nameEn = "Veron Amberstill",
            nameZh = nil,
            titleEn = "Ram Breeder",
            nameZhGap = true,
            locations = {
              1415,
              1426,
            },
            faction = "alliance",
            reputationFactionID = 47,
          },
          restrictions = {
            side = 2,
            lvl = 40,
          },
          markers = {},
          itemID = 5864,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-6898"] = {
      status = "unverified",
      ids = {
        mountJournalID = 24,
        itemIDs = {
          5873,
        },
      },
      identity = {
        names = {
          enUS = "White Ram",
          zhCN = "白山羊",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1415,
              labels = {
                enUS = "东部王国",
                zhCN = "东部王国",
              },
            },
            {
              kind = "zone",
              refID = 1426,
              labels = {
                enUS = "丹莫罗",
                zhCN = "丹莫罗",
              },
            },
            {
              kind = "npc",
              refID = 1261,
              labels = {
                enUS = "Veron Amberstill",
                zhCN = "Veron Amberstill",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 47,
              standing = "EXALTED",
              factionName = {
                enUS = "铁炉堡",
                zhCN = "铁炉堡",
              },
            },
          },
          npc = {
            id = 1261,
            nameEn = "Veron Amberstill",
            nameZh = nil,
            titleEn = "Ram Breeder",
            nameZhGap = true,
            locations = {
              1415,
              1426,
            },
            faction = "alliance",
            reputationFactionID = 47,
          },
          restrictions = {
            side = 2,
            lvl = 40,
          },
          markers = {},
          itemID = 5873,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-6899"] = {
      status = "unverified",
      ids = {
        mountJournalID = 25,
        itemIDs = {
          5872,
        },
      },
      identity = {
        names = {
          enUS = "Brown Ram",
          zhCN = "棕山羊",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1415,
              labels = {
                enUS = "东部王国",
                zhCN = "东部王国",
              },
            },
            {
              kind = "zone",
              refID = 1426,
              labels = {
                enUS = "丹莫罗",
                zhCN = "丹莫罗",
              },
            },
            {
              kind = "npc",
              refID = 1261,
              labels = {
                enUS = "Veron Amberstill",
                zhCN = "Veron Amberstill",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 47,
              standing = "EXALTED",
              factionName = {
                enUS = "铁炉堡",
                zhCN = "铁炉堡",
              },
            },
          },
          npc = {
            id = 1261,
            nameEn = "Veron Amberstill",
            nameZh = nil,
            titleEn = "Ram Breeder",
            nameZhGap = true,
            locations = {
              1415,
              1426,
            },
            faction = "alliance",
            reputationFactionID = 47,
          },
          restrictions = {
            side = 2,
            lvl = 40,
          },
          markers = {},
          itemID = 5872,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-8394"] = {
      status = "unverified",
      ids = {
        mountJournalID = 26,
        itemIDs = {
          8631,
        },
      },
      identity = {
        names = {
          enUS = "Striped Frostsaber",
          zhCN = "条纹霜刃豹",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1414,
              labels = {
                enUS = "卡利姆多",
                zhCN = "卡利姆多",
              },
            },
            {
              kind = "zone",
              refID = 1457,
              labels = {
                enUS = "达纳苏斯",
                zhCN = "达纳苏斯",
              },
            },
            {
              kind = "npc",
              refID = 4730,
              labels = {
                enUS = "Lelanai",
                zhCN = "Lelanai",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 69,
              standing = "EXALTED",
              factionName = {
                enUS = "达纳苏斯",
                zhCN = "达纳苏斯",
              },
            },
          },
          npc = {
            id = 4730,
            nameEn = "Lelanai",
            nameZh = nil,
            titleEn = "Saber Handler",
            nameZhGap = true,
            locations = {
              1414,
              1457,
            },
            faction = "alliance",
            reputationFactionID = 69,
          },
          restrictions = {
            side = 2,
            lvl = 40,
          },
          markers = {},
          itemID = 8631,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-8395"] = {
      status = "unverified",
      ids = {
        mountJournalID = 27,
        itemIDs = {
          8588,
        },
      },
      identity = {
        names = {
          enUS = "Emerald Raptor",
          zhCN = "绿色迅猛龙",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "horde",
          path = {
            {
              kind = "zone",
              refID = 1414,
              labels = {
                enUS = "卡利姆多",
                zhCN = "卡利姆多",
              },
            },
            {
              kind = "zone",
              refID = 1411,
              labels = {
                enUS = "杜隆塔尔",
                zhCN = "杜隆塔尔",
              },
            },
            {
              kind = "npc",
              refID = 7952,
              labels = {
                enUS = "Zjolnir",
                zhCN = "Zjolnir",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 530,
              standing = "EXALTED",
              factionName = {
                enUS = "暗矛巨魔",
                zhCN = "暗矛巨魔",
              },
            },
          },
          npc = {
            id = 7952,
            nameEn = "Zjolnir",
            nameZh = nil,
            titleEn = "Raptor Handler",
            nameZhGap = true,
            locations = {
              1414,
              1411,
            },
            faction = "horde",
            reputationFactionID = 530,
          },
          restrictions = {
            side = 1,
            lvl = 40,
          },
          markers = {},
          itemID = 8588,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-10789"] = {
      status = "unverified",
      ids = {
        mountJournalID = 31,
        itemIDs = {
          8632,
        },
      },
      identity = {
        names = {
          enUS = "Spotted Frostsaber",
          zhCN = "斑点霜刃豹",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1414,
              labels = {
                enUS = "卡利姆多",
                zhCN = "卡利姆多",
              },
            },
            {
              kind = "zone",
              refID = 1457,
              labels = {
                enUS = "达纳苏斯",
                zhCN = "达纳苏斯",
              },
            },
            {
              kind = "npc",
              refID = 4730,
              labels = {
                enUS = "Lelanai",
                zhCN = "Lelanai",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 69,
              standing = "EXALTED",
              factionName = {
                enUS = "达纳苏斯",
                zhCN = "达纳苏斯",
              },
            },
          },
          npc = {
            id = 4730,
            nameEn = "Lelanai",
            nameZh = nil,
            titleEn = "Saber Handler",
            nameZhGap = true,
            locations = {
              1414,
              1457,
            },
            faction = "alliance",
            reputationFactionID = 69,
          },
          restrictions = {
            side = 2,
            lvl = 40,
          },
          markers = {},
          itemID = 8632,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-10793"] = {
      status = "unverified",
      ids = {
        mountJournalID = 34,
        itemIDs = {
          8629,
        },
      },
      identity = {
        names = {
          enUS = "Striped Nightsaber",
          zhCN = "条纹夜刃豹",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1414,
              labels = {
                enUS = "卡利姆多",
                zhCN = "卡利姆多",
              },
            },
            {
              kind = "zone",
              refID = 1457,
              labels = {
                enUS = "达纳苏斯",
                zhCN = "达纳苏斯",
              },
            },
            {
              kind = "npc",
              refID = 4730,
              labels = {
                enUS = "Lelanai",
                zhCN = "Lelanai",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 69,
              standing = "EXALTED",
              factionName = {
                enUS = "达纳苏斯",
                zhCN = "达纳苏斯",
              },
            },
          },
          npc = {
            id = 4730,
            nameEn = "Lelanai",
            nameZh = nil,
            titleEn = "Saber Handler",
            nameZhGap = true,
            locations = {
              1414,
              1457,
            },
            faction = "alliance",
            reputationFactionID = 69,
          },
          restrictions = {
            side = 2,
            lvl = 40,
          },
          markers = {},
          itemID = 8629,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-10796"] = {
      status = "unverified",
      ids = {
        mountJournalID = 36,
        itemIDs = {
          8591,
        },
      },
      identity = {
        names = {
          enUS = "Turquoise Raptor",
          zhCN = "青色迅猛龙",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "horde",
          path = {
            {
              kind = "zone",
              refID = 1414,
              labels = {
                enUS = "卡利姆多",
                zhCN = "卡利姆多",
              },
            },
            {
              kind = "zone",
              refID = 1411,
              labels = {
                enUS = "杜隆塔尔",
                zhCN = "杜隆塔尔",
              },
            },
            {
              kind = "npc",
              refID = 7952,
              labels = {
                enUS = "Zjolnir",
                zhCN = "Zjolnir",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 530,
              standing = "EXALTED",
              factionName = {
                enUS = "暗矛巨魔",
                zhCN = "暗矛巨魔",
              },
            },
          },
          npc = {
            id = 7952,
            nameEn = "Zjolnir",
            nameZh = nil,
            titleEn = "Raptor Handler",
            nameZhGap = true,
            locations = {
              1414,
              1411,
            },
            faction = "horde",
            reputationFactionID = 530,
          },
          restrictions = {
            side = 1,
            lvl = 40,
          },
          markers = {},
          itemID = 8591,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-10799"] = {
      status = "unverified",
      ids = {
        mountJournalID = 38,
        itemIDs = {
          8592,
        },
      },
      identity = {
        names = {
          enUS = "Violet Raptor",
          zhCN = "紫色迅猛龙",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "horde",
          path = {
            {
              kind = "zone",
              refID = 1414,
              labels = {
                enUS = "卡利姆多",
                zhCN = "卡利姆多",
              },
            },
            {
              kind = "zone",
              refID = 1411,
              labels = {
                enUS = "杜隆塔尔",
                zhCN = "杜隆塔尔",
              },
            },
            {
              kind = "npc",
              refID = 7952,
              labels = {
                enUS = "Zjolnir",
                zhCN = "Zjolnir",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 530,
              standing = "EXALTED",
              factionName = {
                enUS = "暗矛巨魔",
                zhCN = "暗矛巨魔",
              },
            },
          },
          npc = {
            id = 7952,
            nameEn = "Zjolnir",
            nameZh = nil,
            titleEn = "Raptor Handler",
            nameZhGap = true,
            locations = {
              1414,
              1411,
            },
            faction = "horde",
            reputationFactionID = 530,
          },
          restrictions = {
            side = 1,
            lvl = 40,
          },
          markers = {},
          itemID = 8592,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-10873"] = {
      status = "unverified",
      ids = {
        mountJournalID = 39,
        itemIDs = {
          8563,
        },
      },
      identity = {
        names = {
          enUS = "Red Mechanostrider",
          zhCN = "红色机械陆行鸟",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1415,
              labels = {
                enUS = "东部王国",
                zhCN = "东部王国",
              },
            },
            {
              kind = "zone",
              refID = 1426,
              labels = {
                enUS = "丹莫罗",
                zhCN = "丹莫罗",
              },
            },
            {
              kind = "npc",
              refID = 7955,
              labels = {
                enUS = "Milli Featherwhistle",
                zhCN = "Milli Featherwhistle",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 54,
              standing = "EXALTED",
              factionName = {
                enUS = "诺莫瑞根流亡者",
                zhCN = "诺莫瑞根流亡者",
              },
            },
          },
          npc = {
            id = 7955,
            nameEn = "Milli Featherwhistle",
            nameZh = nil,
            titleEn = "Mechanostrider Merchant",
            nameZhGap = true,
            locations = {
              1415,
              1426,
            },
            faction = "alliance",
            reputationFactionID = 54,
          },
          restrictions = {
            side = 2,
            lvl = 40,
            requireSkill = 553,
          },
          markers = {},
          itemID = 8563,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-10969"] = {
      status = "unverified",
      ids = {
        mountJournalID = 40,
        itemIDs = {
          8595,
        },
      },
      identity = {
        names = {
          enUS = "Blue Mechanostrider",
          zhCN = "蓝色机械陆行鸟",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1415,
              labels = {
                enUS = "东部王国",
                zhCN = "东部王国",
              },
            },
            {
              kind = "zone",
              refID = 1426,
              labels = {
                enUS = "丹莫罗",
                zhCN = "丹莫罗",
              },
            },
            {
              kind = "npc",
              refID = 7955,
              labels = {
                enUS = "Milli Featherwhistle",
                zhCN = "Milli Featherwhistle",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 54,
              standing = "EXALTED",
              factionName = {
                enUS = "诺莫瑞根流亡者",
                zhCN = "诺莫瑞根流亡者",
              },
            },
          },
          npc = {
            id = 7955,
            nameEn = "Milli Featherwhistle",
            nameZh = nil,
            titleEn = "Mechanostrider Merchant",
            nameZhGap = true,
            locations = {
              1415,
              1426,
            },
            faction = "alliance",
            reputationFactionID = 54,
          },
          restrictions = {
            side = 2,
            lvl = 40,
            requireSkill = 553,
          },
          markers = {},
          itemID = 8595,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-13819"] = {
      status = "unverified",
      ids = {
        mountJournalID = 41,
      },
      identity = {
        names = {
          enUS = "Summon Warhorse",
          zhCN = "军马",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "class_reward",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "neutral",
          path = {
            {
              kind = "class",
              refID = 2,
              labels = {
                enUS = "圣骑士",
                zhCN = "圣骑士",
              },
            },
          },
          requirements = {},
          restrictions = {
            races = {
              1,
              3,
            },
            classes = {
              2,
            },
            lvl = 40,
          },
          markers = {},
        },
        {
          sourceID = "att-2",
          type = "quest",
          priority = 98,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "neutral",
          path = {
            {
              kind = "zone",
              refID = 1415,
              labels = {
                enUS = "东部王国",
                zhCN = "东部王国",
              },
            },
            {
              kind = "zone",
              refID = 1453,
              labels = {
                enUS = "暴风城",
                zhCN = "暴风城",
              },
            },
            {
              kind = "quest",
              refID = 1661,
              labels = {
                enUS = "The Tome of Nobility",
                zhCN = "The Tome of Nobility",
              },
            },
          },
          requirements = {
            questID = 1661,
          },
          restrictions = {
            races = {
              1,
              3,
            },
            classes = {
              2,
            },
          },
          markers = {},
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-17229"] = {
      status = "unverified",
      ids = {
        mountJournalID = 55,
        itemIDs = {
          13086,
        },
      },
      identity = {
        names = {
          enUS = "Winterspring Frostsaber",
          zhCN = "冬泉霜刃豹",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1414,
              labels = {
                enUS = "卡利姆多",
                zhCN = "卡利姆多",
              },
            },
            {
              kind = "zone",
              refID = 1452,
              labels = {
                enUS = "冬泉谷",
                zhCN = "冬泉谷",
              },
            },
            {
              kind = "npc",
              refID = 10618,
              labels = {
                enUS = "Rivern Frostwind",
                zhCN = "Rivern Frostwind",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 589,
              standing = "EXALTED",
              factionName = {
                enUS = "冬刃豹训练师",
                zhCN = "冬刃豹训练师",
              },
            },
          },
          npc = {
            id = 10618,
            nameEn = "Rivern Frostwind",
            nameZh = nil,
            titleEn = "Wintersaber Trainer",
            nameZhGap = true,
            locations = {
              1414,
              1452,
            },
            faction = "alliance",
            reputationFactionID = 589,
          },
          restrictions = {
            side = 2,
            lvl = 60,
          },
          markers = {},
          itemID = 13086,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-17453"] = {
      status = "unverified",
      ids = {
        mountJournalID = 57,
        itemIDs = {
          13321,
        },
      },
      identity = {
        names = {
          enUS = "Green Mechanostrider",
          zhCN = "绿色机械陆行鸟",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1415,
              labels = {
                enUS = "东部王国",
                zhCN = "东部王国",
              },
            },
            {
              kind = "zone",
              refID = 1426,
              labels = {
                enUS = "丹莫罗",
                zhCN = "丹莫罗",
              },
            },
            {
              kind = "npc",
              refID = 7955,
              labels = {
                enUS = "Milli Featherwhistle",
                zhCN = "Milli Featherwhistle",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 54,
              standing = "EXALTED",
              factionName = {
                enUS = "诺莫瑞根流亡者",
                zhCN = "诺莫瑞根流亡者",
              },
            },
          },
          npc = {
            id = 7955,
            nameEn = "Milli Featherwhistle",
            nameZh = nil,
            titleEn = "Mechanostrider Merchant",
            nameZhGap = true,
            locations = {
              1415,
              1426,
            },
            faction = "alliance",
            reputationFactionID = 54,
          },
          restrictions = {
            side = 2,
            lvl = 40,
            requireSkill = 553,
          },
          markers = {},
          itemID = 13321,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-17454"] = {
      status = "unverified",
      ids = {
        mountJournalID = 58,
        itemIDs = {
          13322,
        },
      },
      identity = {
        names = {
          enUS = "Unpainted Mechanostrider",
          zhCN = "未涂色的机械陆行鸟",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1415,
              labels = {
                enUS = "东部王国",
                zhCN = "东部王国",
              },
            },
            {
              kind = "zone",
              refID = 1426,
              labels = {
                enUS = "丹莫罗",
                zhCN = "丹莫罗",
              },
            },
            {
              kind = "npc",
              refID = 7955,
              labels = {
                enUS = "Milli Featherwhistle",
                zhCN = "Milli Featherwhistle",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 54,
              standing = "EXALTED",
              factionName = {
                enUS = "诺莫瑞根流亡者",
                zhCN = "诺莫瑞根流亡者",
              },
            },
          },
          npc = {
            id = 7955,
            nameEn = "Milli Featherwhistle",
            nameZh = nil,
            titleEn = "Mechanostrider Merchant",
            nameZhGap = true,
            locations = {
              1415,
              1426,
            },
            faction = "alliance",
            reputationFactionID = 54,
          },
          restrictions = {
            side = 2,
            lvl = 40,
            requireSkill = 553,
          },
          markers = {},
          itemID = 13322,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-17462"] = {
      status = "unverified",
      ids = {
        mountJournalID = 65,
        itemIDs = {
          13331,
        },
      },
      identity = {
        names = {
          enUS = "Red Skeletal Horse",
          zhCN = "红色骸骨军马",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "horde",
          path = {
            {
              kind = "zone",
              refID = 1415,
              labels = {
                enUS = "东部王国",
                zhCN = "东部王国",
              },
            },
            {
              kind = "zone",
              refID = 1420,
              labels = {
                enUS = "提瑞斯法林地",
                zhCN = "提瑞斯法林地",
              },
            },
            {
              kind = "npc",
              refID = 4731,
              labels = {
                enUS = "Zachariah Post",
                zhCN = "Zachariah Post",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 68,
              standing = "EXALTED",
              factionName = {
                enUS = "幽暗城",
                zhCN = "幽暗城",
              },
            },
          },
          npc = {
            id = 4731,
            nameEn = "Zachariah Post",
            nameZh = nil,
            titleEn = "Undead Horse Merchant",
            nameZhGap = true,
            locations = {
              1415,
              1420,
            },
            faction = "horde",
            reputationFactionID = 68,
          },
          restrictions = {
            side = 1,
            lvl = 40,
            requireSkill = 554,
          },
          markers = {},
          itemID = 13331,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-17463"] = {
      status = "unverified",
      ids = {
        mountJournalID = 66,
        itemIDs = {
          13332,
        },
      },
      identity = {
        names = {
          enUS = "Blue Skeletal Horse",
          zhCN = "蓝色骸骨军马",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "horde",
          path = {
            {
              kind = "zone",
              refID = 1415,
              labels = {
                enUS = "东部王国",
                zhCN = "东部王国",
              },
            },
            {
              kind = "zone",
              refID = 1420,
              labels = {
                enUS = "提瑞斯法林地",
                zhCN = "提瑞斯法林地",
              },
            },
            {
              kind = "npc",
              refID = 4731,
              labels = {
                enUS = "Zachariah Post",
                zhCN = "Zachariah Post",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 68,
              standing = "EXALTED",
              factionName = {
                enUS = "幽暗城",
                zhCN = "幽暗城",
              },
            },
          },
          npc = {
            id = 4731,
            nameEn = "Zachariah Post",
            nameZh = nil,
            titleEn = "Undead Horse Merchant",
            nameZhGap = true,
            locations = {
              1415,
              1420,
            },
            faction = "horde",
            reputationFactionID = 68,
          },
          restrictions = {
            side = 1,
            lvl = 40,
            requireSkill = 554,
          },
          markers = {},
          itemID = 13332,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-17464"] = {
      status = "unverified",
      ids = {
        mountJournalID = 67,
        itemIDs = {
          13333,
        },
      },
      identity = {
        names = {
          enUS = "Brown Skeletal Horse",
          zhCN = "棕色骸骨军马",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "horde",
          path = {
            {
              kind = "zone",
              refID = 1415,
              labels = {
                enUS = "东部王国",
                zhCN = "东部王国",
              },
            },
            {
              kind = "zone",
              refID = 1420,
              labels = {
                enUS = "提瑞斯法林地",
                zhCN = "提瑞斯法林地",
              },
            },
            {
              kind = "npc",
              refID = 4731,
              labels = {
                enUS = "Zachariah Post",
                zhCN = "Zachariah Post",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 68,
              standing = "EXALTED",
              factionName = {
                enUS = "幽暗城",
                zhCN = "幽暗城",
              },
            },
          },
          npc = {
            id = 4731,
            nameEn = "Zachariah Post",
            nameZh = nil,
            titleEn = "Undead Horse Merchant",
            nameZhGap = true,
            locations = {
              1415,
              1420,
            },
            faction = "horde",
            reputationFactionID = 68,
          },
          restrictions = {
            side = 1,
            lvl = 40,
            requireSkill = 554,
          },
          markers = {},
          itemID = 13333,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-17465"] = {
      status = "unverified",
      ids = {
        mountJournalID = 68,
        itemIDs = {
          13334,
        },
      },
      identity = {
        names = {
          enUS = "Green Skeletal Warhorse",
          zhCN = "绿色骸骨战马",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "horde",
          path = {
            {
              kind = "zone",
              refID = 1415,
              labels = {
                enUS = "东部王国",
                zhCN = "东部王国",
              },
            },
            {
              kind = "zone",
              refID = 1420,
              labels = {
                enUS = "提瑞斯法林地",
                zhCN = "提瑞斯法林地",
              },
            },
            {
              kind = "npc",
              refID = 4731,
              labels = {
                enUS = "Zachariah Post",
                zhCN = "Zachariah Post",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 68,
              standing = "EXALTED",
              factionName = {
                enUS = "幽暗城",
                zhCN = "幽暗城",
              },
            },
          },
          npc = {
            id = 4731,
            nameEn = "Zachariah Post",
            nameZh = nil,
            titleEn = "Undead Horse Merchant",
            nameZhGap = true,
            locations = {
              1415,
              1420,
            },
            faction = "horde",
            reputationFactionID = 68,
          },
          restrictions = {
            side = 1,
            lvl = 60,
            requireSkill = 554,
          },
          markers = {},
          itemID = 13334,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-17481"] = {
      status = "unverified",
      ids = {
        mountJournalID = 69,
        itemIDs = {
          13335,
        },
      },
      identity = {
        names = {
          enUS = "Rivendare's Deathcharger",
          zhCN = "瑞文戴尔的死亡战马",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "boss_drop",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "neutral",
          path = {
            {
              kind = "instance",
              refID = 236,
              labels = {
                enUS = "Stratholme",
                zhCN = "Stratholme",
              },
            },
            {
              kind = "npc",
              refID = 10440,
              labels = {
                enUS = "Baron Rivendare",
                zhCN = "Baron Rivendare",
              },
            },
          },
          requirements = {},
          npc = {
            id = 10440,
            nameEn = nil,
            nameZh = nil,
            nameZhGap = true,
            locations = {
              236,
            },
            faction = "neutral",
          },
          restrictions = {
            lvl = 60,
          },
          markers = {},
          itemID = 13335,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-18989"] = {
      status = "unverified",
      ids = {
        mountJournalID = 71,
        itemIDs = {
          15277,
        },
      },
      identity = {
        names = {
          enUS = "Gray Kodo",
          zhCN = "灰色科多兽",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "horde",
          path = {
            {
              kind = "zone",
              refID = 1414,
              labels = {
                enUS = "卡利姆多",
                zhCN = "卡利姆多",
              },
            },
            {
              kind = "zone",
              refID = 1412,
              labels = {
                enUS = "莫高雷",
                zhCN = "莫高雷",
              },
            },
            {
              kind = "npc",
              refID = 3685,
              labels = {
                enUS = "Harb Clawhoof",
                zhCN = "Harb Clawhoof",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 81,
              standing = "EXALTED",
              factionName = {
                enUS = "雷霆崖",
                zhCN = "雷霆崖",
              },
            },
          },
          npc = {
            id = 3685,
            nameEn = "Harb Clawhoof",
            nameZh = nil,
            titleEn = "Kodo Mounts",
            nameZhGap = true,
            locations = {
              1414,
              1412,
            },
            faction = "horde",
            reputationFactionID = 81,
          },
          restrictions = {
            side = 1,
            lvl = 40,
          },
          markers = {},
          itemID = 15277,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-18990"] = {
      status = "unverified",
      ids = {
        mountJournalID = 72,
        itemIDs = {
          15290,
        },
      },
      identity = {
        names = {
          enUS = "Brown Kodo",
          zhCN = "棕色科多兽",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "horde",
          path = {
            {
              kind = "zone",
              refID = 1414,
              labels = {
                enUS = "卡利姆多",
                zhCN = "卡利姆多",
              },
            },
            {
              kind = "zone",
              refID = 1412,
              labels = {
                enUS = "莫高雷",
                zhCN = "莫高雷",
              },
            },
            {
              kind = "npc",
              refID = 3685,
              labels = {
                enUS = "Harb Clawhoof",
                zhCN = "Harb Clawhoof",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 81,
              standing = "EXALTED",
              factionName = {
                enUS = "雷霆崖",
                zhCN = "雷霆崖",
              },
            },
          },
          npc = {
            id = 3685,
            nameEn = "Harb Clawhoof",
            nameZh = nil,
            titleEn = "Kodo Mounts",
            nameZhGap = true,
            locations = {
              1414,
              1412,
            },
            faction = "horde",
            reputationFactionID = 81,
          },
          restrictions = {
            side = 1,
            lvl = 40,
          },
          markers = {},
          itemID = 15290,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-22717"] = {
      status = "unverified",
      ids = {
        mountJournalID = 75,
        itemIDs = {
          18241,
        },
      },
      identity = {
        names = {
          enUS = "Black War Steed",
          zhCN = "黑色战驹",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1415,
              labels = {
                enUS = "东部王国",
                zhCN = "东部王国",
              },
            },
            {
              kind = "zone",
              refID = 1453,
              labels = {
                enUS = "暴风城",
                zhCN = "暴风城",
              },
            },
            {
              kind = "npc",
              refID = 12783,
              labels = {
                enUS = "Lieutenant Karter",
                zhCN = "Lieutenant Karter",
              },
            },
          },
          requirements = {
            costs = {
              {
                type = "money",
                amountCopper = 1000000,
              },
            },
          },
          npc = {
            id = 12783,
            nameEn = "Lieutenant Karter",
            nameZh = nil,
            titleEn = "Mount Vendor",
            nameZhGap = true,
            locations = {
              1415,
              1453,
            },
            faction = "alliance",
          },
          restrictions = {
            side = 2,
            lvl = 40,
          },
          markers = {
            pvp = 1,
          },
          itemID = 18241,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-22718"] = {
      status = "unverified",
      ids = {
        mountJournalID = 76,
        itemIDs = {
          18247,
        },
      },
      identity = {
        names = {
          enUS = "Black War Kodo",
          zhCN = "黑色作战科多兽",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "horde",
          path = {
            {
              kind = "zone",
              refID = 1414,
              labels = {
                enUS = "卡利姆多",
                zhCN = "卡利姆多",
              },
            },
            {
              kind = "zone",
              refID = 1454,
              labels = {
                enUS = "奥格瑞玛",
                zhCN = "奥格瑞玛",
              },
            },
            {
              kind = "npc",
              refID = 12796,
              labels = {
                enUS = "Raider Bork <War Mount Quartermaster> / Raider Bork",
                zhCN = "Raider Bork <War Mount Quartermaster> / Raider Bork",
              },
            },
          },
          requirements = {},
          npc = {
            id = 12796,
            nameEn = "Raider Bork <War Mount Quartermaster> / Raider Bork",
            nameZh = nil,
            titleEn = "Mount Quartermaster",
            nameZhGap = true,
            locations = {
              1414,
              1454,
            },
            faction = "horde",
          },
          restrictions = {
            side = 1,
            lvl = 40,
          },
          markers = {
            pvp = 1,
          },
          itemID = 18247,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-22719"] = {
      status = "unverified",
      ids = {
        mountJournalID = 77,
        itemIDs = {
          18243,
        },
      },
      identity = {
        names = {
          enUS = "Black Battlestrider",
          zhCN = "黑色作战机械陆行鸟",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1415,
              labels = {
                enUS = "东部王国",
                zhCN = "东部王国",
              },
            },
            {
              kind = "zone",
              refID = 1453,
              labels = {
                enUS = "暴风城",
                zhCN = "暴风城",
              },
            },
            {
              kind = "npc",
              refID = 12783,
              labels = {
                enUS = "Lieutenant Karter",
                zhCN = "Lieutenant Karter",
              },
            },
          },
          requirements = {
            costs = {
              {
                type = "money",
                amountCopper = 1000000,
              },
            },
          },
          npc = {
            id = 12783,
            nameEn = "Lieutenant Karter",
            nameZh = nil,
            titleEn = "Mount Vendor",
            nameZhGap = true,
            locations = {
              1415,
              1453,
            },
            faction = "alliance",
          },
          restrictions = {
            side = 2,
            lvl = 40,
            requireSkill = 553,
          },
          markers = {
            pvp = 1,
          },
          itemID = 18243,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-22720"] = {
      status = "unverified",
      ids = {
        mountJournalID = 78,
        itemIDs = {
          18244,
        },
      },
      identity = {
        names = {
          enUS = "Black War Ram",
          zhCN = "黑色战羊",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1415,
              labels = {
                enUS = "东部王国",
                zhCN = "东部王国",
              },
            },
            {
              kind = "zone",
              refID = 1453,
              labels = {
                enUS = "暴风城",
                zhCN = "暴风城",
              },
            },
            {
              kind = "npc",
              refID = 12783,
              labels = {
                enUS = "Lieutenant Karter",
                zhCN = "Lieutenant Karter",
              },
            },
          },
          requirements = {
            costs = {
              {
                type = "money",
                amountCopper = 1000000,
              },
            },
          },
          npc = {
            id = 12783,
            nameEn = "Lieutenant Karter",
            nameZh = nil,
            titleEn = "Mount Vendor",
            nameZhGap = true,
            locations = {
              1415,
              1453,
            },
            faction = "alliance",
          },
          restrictions = {
            side = 2,
            lvl = 40,
          },
          markers = {
            pvp = 1,
          },
          itemID = 18244,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-22721"] = {
      status = "unverified",
      ids = {
        mountJournalID = 79,
        itemIDs = {
          18246,
        },
      },
      identity = {
        names = {
          enUS = "Black War Raptor",
          zhCN = "黑色作战迅猛龙",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "horde",
          path = {
            {
              kind = "zone",
              refID = 1414,
              labels = {
                enUS = "卡利姆多",
                zhCN = "卡利姆多",
              },
            },
            {
              kind = "zone",
              refID = 1454,
              labels = {
                enUS = "奥格瑞玛",
                zhCN = "奥格瑞玛",
              },
            },
            {
              kind = "npc",
              refID = 12796,
              labels = {
                enUS = "Raider Bork <War Mount Quartermaster> / Raider Bork",
                zhCN = "Raider Bork <War Mount Quartermaster> / Raider Bork",
              },
            },
          },
          requirements = {},
          npc = {
            id = 12796,
            nameEn = "Raider Bork <War Mount Quartermaster> / Raider Bork",
            nameZh = nil,
            titleEn = "Mount Quartermaster",
            nameZhGap = true,
            locations = {
              1414,
              1454,
            },
            faction = "horde",
          },
          restrictions = {
            side = 1,
            lvl = 40,
          },
          markers = {
            pvp = 1,
          },
          itemID = 18246,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-22722"] = {
      status = "unverified",
      ids = {
        mountJournalID = 80,
        itemIDs = {
          18248,
        },
      },
      identity = {
        names = {
          enUS = "Red Skeletal Warhorse",
          zhCN = "红色骷髅战马",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "horde",
          path = {
            {
              kind = "zone",
              refID = 1414,
              labels = {
                enUS = "卡利姆多",
                zhCN = "卡利姆多",
              },
            },
            {
              kind = "zone",
              refID = 1454,
              labels = {
                enUS = "奥格瑞玛",
                zhCN = "奥格瑞玛",
              },
            },
            {
              kind = "npc",
              refID = 12796,
              labels = {
                enUS = "Raider Bork <War Mount Quartermaster> / Raider Bork",
                zhCN = "Raider Bork <War Mount Quartermaster> / Raider Bork",
              },
            },
          },
          requirements = {},
          npc = {
            id = 12796,
            nameEn = "Raider Bork <War Mount Quartermaster> / Raider Bork",
            nameZh = nil,
            titleEn = "Mount Quartermaster",
            nameZhGap = true,
            locations = {
              1414,
              1454,
            },
            faction = "horde",
          },
          restrictions = {
            side = 1,
            lvl = 40,
            requireSkill = 554,
          },
          markers = {
            pvp = 1,
          },
          itemID = 18248,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-22723"] = {
      status = "unverified",
      ids = {
        mountJournalID = 81,
        itemIDs = {
          18242,
        },
      },
      identity = {
        names = {
          enUS = "Black War Tiger",
          zhCN = "黑色战豹",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1415,
              labels = {
                enUS = "东部王国",
                zhCN = "东部王国",
              },
            },
            {
              kind = "zone",
              refID = 1453,
              labels = {
                enUS = "暴风城",
                zhCN = "暴风城",
              },
            },
            {
              kind = "npc",
              refID = 12783,
              labels = {
                enUS = "Lieutenant Karter",
                zhCN = "Lieutenant Karter",
              },
            },
          },
          requirements = {
            costs = {
              {
                type = "money",
                amountCopper = 1000000,
              },
            },
          },
          npc = {
            id = 12783,
            nameEn = "Lieutenant Karter",
            nameZh = nil,
            titleEn = "Mount Vendor",
            nameZhGap = true,
            locations = {
              1415,
              1453,
            },
            faction = "alliance",
          },
          restrictions = {
            side = 2,
            lvl = 40,
          },
          markers = {
            pvp = 1,
          },
          itemID = 18242,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-22724"] = {
      status = "unverified",
      ids = {
        mountJournalID = 82,
        itemIDs = {
          18245,
        },
      },
      identity = {
        names = {
          enUS = "Black War Wolf",
          zhCN = "黑色战狼",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "horde",
          path = {
            {
              kind = "zone",
              refID = 1414,
              labels = {
                enUS = "卡利姆多",
                zhCN = "卡利姆多",
              },
            },
            {
              kind = "zone",
              refID = 1454,
              labels = {
                enUS = "奥格瑞玛",
                zhCN = "奥格瑞玛",
              },
            },
            {
              kind = "npc",
              refID = 12796,
              labels = {
                enUS = "Raider Bork <War Mount Quartermaster> / Raider Bork",
                zhCN = "Raider Bork <War Mount Quartermaster> / Raider Bork",
              },
            },
          },
          requirements = {},
          npc = {
            id = 12796,
            nameEn = "Raider Bork <War Mount Quartermaster> / Raider Bork",
            nameZh = nil,
            titleEn = "Mount Quartermaster",
            nameZhGap = true,
            locations = {
              1414,
              1454,
            },
            faction = "horde",
          },
          restrictions = {
            side = 1,
            lvl = 40,
          },
          markers = {
            pvp = 1,
          },
          itemID = 18245,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-23161"] = {
      status = "unverified",
      ids = {
        mountJournalID = 83,
      },
      identity = {
        names = {
          enUS = "Summon Dreadsteed",
          zhCN = "召唤恐惧战马",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "quest",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "neutral",
          path = {
            {
              kind = "instance",
              refID = 230,
              labels = {
                enUS = "Dire Maul",
                zhCN = "Dire Maul",
              },
            },
            {
              kind = "quest",
              refID = 7631,
              labels = {
                enUS = "Dreadsteed of Xoroth",
                zhCN = "Dreadsteed of Xoroth",
              },
            },
          },
          requirements = {
            questID = 7631,
          },
          restrictions = {
            classes = {
              9,
            },
          },
          markers = {},
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-23214"] = {
      status = "unverified",
      ids = {
        mountJournalID = 84,
      },
      identity = {
        names = {
          enUS = "Summon Charger",
          zhCN = "战马",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "quest",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "instance",
              refID = 246,
              labels = {
                enUS = "Scholomance",
                zhCN = "Scholomance",
              },
            },
            {
              kind = "quest",
              refID = 7647,
              labels = {
                enUS = "Judgment and Redemption",
                zhCN = "Judgment and Redemption",
              },
            },
          },
          requirements = {
            questID = 7647,
          },
          restrictions = {
            side = 2,
            races = {
              1,
              3,
            },
            classes = {
              2,
            },
            lvl = 60,
          },
          markers = {},
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-23219"] = {
      status = "unverified",
      ids = {
        mountJournalID = 85,
        itemIDs = {
          18767,
        },
      },
      identity = {
        names = {
          enUS = "Swift Mistsaber",
          zhCN = "迅捷雾刃豹",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1414,
              labels = {
                enUS = "卡利姆多",
                zhCN = "卡利姆多",
              },
            },
            {
              kind = "zone",
              refID = 1457,
              labels = {
                enUS = "达纳苏斯",
                zhCN = "达纳苏斯",
              },
            },
            {
              kind = "npc",
              refID = 4730,
              labels = {
                enUS = "Lelanai",
                zhCN = "Lelanai",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 69,
              standing = "EXALTED",
              factionName = {
                enUS = "达纳苏斯",
                zhCN = "达纳苏斯",
              },
            },
          },
          npc = {
            id = 4730,
            nameEn = "Lelanai",
            nameZh = nil,
            titleEn = "Saber Handler",
            nameZhGap = true,
            locations = {
              1414,
              1457,
            },
            faction = "alliance",
            reputationFactionID = 69,
          },
          restrictions = {
            side = 2,
            lvl = 60,
          },
          markers = {},
          itemID = 18767,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-23221"] = {
      status = "unverified",
      ids = {
        mountJournalID = 87,
        itemIDs = {
          18766,
        },
      },
      identity = {
        names = {
          enUS = "Swift Frostsaber",
          zhCN = "迅捷霜刃豹",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1414,
              labels = {
                enUS = "卡利姆多",
                zhCN = "卡利姆多",
              },
            },
            {
              kind = "zone",
              refID = 1457,
              labels = {
                enUS = "达纳苏斯",
                zhCN = "达纳苏斯",
              },
            },
            {
              kind = "npc",
              refID = 4730,
              labels = {
                enUS = "Lelanai",
                zhCN = "Lelanai",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 69,
              standing = "EXALTED",
              factionName = {
                enUS = "达纳苏斯",
                zhCN = "达纳苏斯",
              },
            },
          },
          npc = {
            id = 4730,
            nameEn = "Lelanai",
            nameZh = nil,
            titleEn = "Saber Handler",
            nameZhGap = true,
            locations = {
              1414,
              1457,
            },
            faction = "alliance",
            reputationFactionID = 69,
          },
          restrictions = {
            side = 2,
            lvl = 60,
          },
          markers = {},
          itemID = 18766,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-23222"] = {
      status = "unverified",
      ids = {
        mountJournalID = 88,
        itemIDs = {
          18774,
        },
      },
      identity = {
        names = {
          enUS = "Swift Yellow Mechanostrider",
          zhCN = "迅捷黄色机械陆行鸟",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1415,
              labels = {
                enUS = "东部王国",
                zhCN = "东部王国",
              },
            },
            {
              kind = "zone",
              refID = 1426,
              labels = {
                enUS = "丹莫罗",
                zhCN = "丹莫罗",
              },
            },
            {
              kind = "npc",
              refID = 7955,
              labels = {
                enUS = "Milli Featherwhistle",
                zhCN = "Milli Featherwhistle",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 54,
              standing = "EXALTED",
              factionName = {
                enUS = "诺莫瑞根流亡者",
                zhCN = "诺莫瑞根流亡者",
              },
            },
          },
          npc = {
            id = 7955,
            nameEn = "Milli Featherwhistle",
            nameZh = nil,
            titleEn = "Mechanostrider Merchant",
            nameZhGap = true,
            locations = {
              1415,
              1426,
            },
            faction = "alliance",
            reputationFactionID = 54,
          },
          restrictions = {
            side = 2,
            lvl = 60,
            requireSkill = 553,
          },
          markers = {},
          itemID = 18774,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-23223"] = {
      status = "unverified",
      ids = {
        mountJournalID = 89,
        itemIDs = {
          18773,
        },
      },
      identity = {
        names = {
          enUS = "Swift White Mechanostrider",
          zhCN = "迅捷白色机械陆行鸟",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1415,
              labels = {
                enUS = "东部王国",
                zhCN = "东部王国",
              },
            },
            {
              kind = "zone",
              refID = 1426,
              labels = {
                enUS = "丹莫罗",
                zhCN = "丹莫罗",
              },
            },
            {
              kind = "npc",
              refID = 7955,
              labels = {
                enUS = "Milli Featherwhistle",
                zhCN = "Milli Featherwhistle",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 54,
              standing = "EXALTED",
              factionName = {
                enUS = "诺莫瑞根流亡者",
                zhCN = "诺莫瑞根流亡者",
              },
            },
          },
          npc = {
            id = 7955,
            nameEn = "Milli Featherwhistle",
            nameZh = nil,
            titleEn = "Mechanostrider Merchant",
            nameZhGap = true,
            locations = {
              1415,
              1426,
            },
            faction = "alliance",
            reputationFactionID = 54,
          },
          restrictions = {
            side = 2,
            lvl = 60,
            requireSkill = 553,
          },
          markers = {},
          itemID = 18773,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-23225"] = {
      status = "unverified",
      ids = {
        mountJournalID = 90,
        itemIDs = {
          18772,
        },
      },
      identity = {
        names = {
          enUS = "Swift Green Mechanostrider",
          zhCN = "迅捷绿色机械陆行鸟",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1415,
              labels = {
                enUS = "东部王国",
                zhCN = "东部王国",
              },
            },
            {
              kind = "zone",
              refID = 1426,
              labels = {
                enUS = "丹莫罗",
                zhCN = "丹莫罗",
              },
            },
            {
              kind = "npc",
              refID = 7955,
              labels = {
                enUS = "Milli Featherwhistle",
                zhCN = "Milli Featherwhistle",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 54,
              standing = "EXALTED",
              factionName = {
                enUS = "诺莫瑞根流亡者",
                zhCN = "诺莫瑞根流亡者",
              },
            },
          },
          npc = {
            id = 7955,
            nameEn = "Milli Featherwhistle",
            nameZh = nil,
            titleEn = "Mechanostrider Merchant",
            nameZhGap = true,
            locations = {
              1415,
              1426,
            },
            faction = "alliance",
            reputationFactionID = 54,
          },
          restrictions = {
            side = 2,
            lvl = 60,
            requireSkill = 553,
          },
          markers = {},
          itemID = 18772,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-23227"] = {
      status = "unverified",
      ids = {
        mountJournalID = 91,
        itemIDs = {
          18776,
        },
      },
      identity = {
        names = {
          enUS = "Swift Palomino",
          zhCN = "迅捷褐色马",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1414,
              labels = {
                enUS = "卡利姆多",
                zhCN = "卡利姆多",
              },
            },
            {
              kind = "zone",
              refID = 1445,
              labels = {
                enUS = "尘泥沼泽",
                zhCN = "尘泥沼泽",
              },
            },
            {
              kind = "npc",
              refID = 4885,
              labels = {
                enUS = "Gregor MacVince",
                zhCN = "Gregor MacVince",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 72,
              standing = "EXALTED",
              factionName = {
                enUS = "暴风城",
                zhCN = "暴风城",
              },
            },
          },
          npc = {
            id = 4885,
            nameEn = "Gregor MacVince",
            nameZh = nil,
            titleEn = "Horse Breeder",
            nameZhGap = true,
            locations = {
              1414,
              1445,
            },
            faction = "alliance",
            reputationFactionID = 72,
          },
          restrictions = {
            side = 2,
            lvl = 60,
          },
          markers = {},
          itemID = 18776,
        },
        {
          sourceID = "att-2",
          type = "reputation_vendor",
          priority = 98,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1415,
              labels = {
                enUS = "东部王国",
                zhCN = "东部王国",
              },
            },
            {
              kind = "zone",
              refID = 1429,
              labels = {
                enUS = "艾尔文森林",
                zhCN = "艾尔文森林",
              },
            },
            {
              kind = "npc",
              refID = 384,
              labels = {
                enUS = "Katie Hunter",
                zhCN = "Katie Hunter",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 72,
              standing = "EXALTED",
              factionName = {
                enUS = "暴风城",
                zhCN = "暴风城",
              },
            },
          },
          npc = {
            id = 384,
            nameEn = "Katie Hunter",
            nameZh = nil,
            titleEn = "Horse Breeder",
            nameZhGap = true,
            locations = {
              1415,
              1429,
            },
            faction = "alliance",
            reputationFactionID = 72,
          },
          restrictions = {
            side = 2,
            lvl = 60,
          },
          markers = {},
          itemID = 18776,
        },
        {
          sourceID = "att-3",
          type = "reputation_vendor",
          priority = 97,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1415,
              labels = {
                enUS = "东部王国",
                zhCN = "东部王国",
              },
            },
            {
              kind = "zone",
              refID = 1424,
              labels = {
                enUS = "希尔斯布莱德丘陵",
                zhCN = "希尔斯布莱德丘陵",
              },
            },
            {
              kind = "npc",
              refID = 2357,
              labels = {
                enUS = "Merideth Carlson",
                zhCN = "Merideth Carlson",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 72,
              standing = "EXALTED",
              factionName = {
                enUS = "暴风城",
                zhCN = "暴风城",
              },
            },
          },
          npc = {
            id = 2357,
            nameEn = "Merideth Carlson",
            nameZh = nil,
            titleEn = "Horse Breeder",
            nameZhGap = true,
            locations = {
              1415,
              1424,
            },
            faction = "alliance",
            reputationFactionID = 72,
          },
          restrictions = {
            side = 2,
            lvl = 60,
          },
          markers = {},
          itemID = 18776,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-23228"] = {
      status = "unverified",
      ids = {
        mountJournalID = 92,
        itemIDs = {
          18778,
        },
      },
      identity = {
        names = {
          enUS = "Swift White Steed",
          zhCN = "迅捷白马",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1414,
              labels = {
                enUS = "卡利姆多",
                zhCN = "卡利姆多",
              },
            },
            {
              kind = "zone",
              refID = 1445,
              labels = {
                enUS = "尘泥沼泽",
                zhCN = "尘泥沼泽",
              },
            },
            {
              kind = "npc",
              refID = 4885,
              labels = {
                enUS = "Gregor MacVince",
                zhCN = "Gregor MacVince",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 72,
              standing = "EXALTED",
              factionName = {
                enUS = "暴风城",
                zhCN = "暴风城",
              },
            },
          },
          npc = {
            id = 4885,
            nameEn = "Gregor MacVince",
            nameZh = nil,
            titleEn = "Horse Breeder",
            nameZhGap = true,
            locations = {
              1414,
              1445,
            },
            faction = "alliance",
            reputationFactionID = 72,
          },
          restrictions = {
            side = 2,
            lvl = 60,
          },
          markers = {},
          itemID = 18778,
        },
        {
          sourceID = "att-2",
          type = "reputation_vendor",
          priority = 98,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1415,
              labels = {
                enUS = "东部王国",
                zhCN = "东部王国",
              },
            },
            {
              kind = "zone",
              refID = 1429,
              labels = {
                enUS = "艾尔文森林",
                zhCN = "艾尔文森林",
              },
            },
            {
              kind = "npc",
              refID = 384,
              labels = {
                enUS = "Katie Hunter",
                zhCN = "Katie Hunter",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 72,
              standing = "EXALTED",
              factionName = {
                enUS = "暴风城",
                zhCN = "暴风城",
              },
            },
          },
          npc = {
            id = 384,
            nameEn = "Katie Hunter",
            nameZh = nil,
            titleEn = "Horse Breeder",
            nameZhGap = true,
            locations = {
              1415,
              1429,
            },
            faction = "alliance",
            reputationFactionID = 72,
          },
          restrictions = {
            side = 2,
            lvl = 60,
          },
          markers = {},
          itemID = 18778,
        },
        {
          sourceID = "att-3",
          type = "reputation_vendor",
          priority = 97,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1415,
              labels = {
                enUS = "东部王国",
                zhCN = "东部王国",
              },
            },
            {
              kind = "zone",
              refID = 1424,
              labels = {
                enUS = "希尔斯布莱德丘陵",
                zhCN = "希尔斯布莱德丘陵",
              },
            },
            {
              kind = "npc",
              refID = 2357,
              labels = {
                enUS = "Merideth Carlson",
                zhCN = "Merideth Carlson",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 72,
              standing = "EXALTED",
              factionName = {
                enUS = "暴风城",
                zhCN = "暴风城",
              },
            },
          },
          npc = {
            id = 2357,
            nameEn = "Merideth Carlson",
            nameZh = nil,
            titleEn = "Horse Breeder",
            nameZhGap = true,
            locations = {
              1415,
              1424,
            },
            faction = "alliance",
            reputationFactionID = 72,
          },
          restrictions = {
            side = 2,
            lvl = 60,
          },
          markers = {},
          itemID = 18778,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-23229"] = {
      status = "unverified",
      ids = {
        mountJournalID = 93,
        itemIDs = {
          18777,
        },
      },
      identity = {
        names = {
          enUS = "Swift Brown Steed",
          zhCN = "迅捷棕马",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1414,
              labels = {
                enUS = "卡利姆多",
                zhCN = "卡利姆多",
              },
            },
            {
              kind = "zone",
              refID = 1445,
              labels = {
                enUS = "尘泥沼泽",
                zhCN = "尘泥沼泽",
              },
            },
            {
              kind = "npc",
              refID = 4885,
              labels = {
                enUS = "Gregor MacVince",
                zhCN = "Gregor MacVince",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 72,
              standing = "EXALTED",
              factionName = {
                enUS = "暴风城",
                zhCN = "暴风城",
              },
            },
          },
          npc = {
            id = 4885,
            nameEn = "Gregor MacVince",
            nameZh = nil,
            titleEn = "Horse Breeder",
            nameZhGap = true,
            locations = {
              1414,
              1445,
            },
            faction = "alliance",
            reputationFactionID = 72,
          },
          restrictions = {
            side = 2,
            lvl = 60,
          },
          markers = {},
          itemID = 18777,
        },
        {
          sourceID = "att-2",
          type = "reputation_vendor",
          priority = 98,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1415,
              labels = {
                enUS = "东部王国",
                zhCN = "东部王国",
              },
            },
            {
              kind = "zone",
              refID = 1429,
              labels = {
                enUS = "艾尔文森林",
                zhCN = "艾尔文森林",
              },
            },
            {
              kind = "npc",
              refID = 384,
              labels = {
                enUS = "Katie Hunter",
                zhCN = "Katie Hunter",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 72,
              standing = "EXALTED",
              factionName = {
                enUS = "暴风城",
                zhCN = "暴风城",
              },
            },
          },
          npc = {
            id = 384,
            nameEn = "Katie Hunter",
            nameZh = nil,
            titleEn = "Horse Breeder",
            nameZhGap = true,
            locations = {
              1415,
              1429,
            },
            faction = "alliance",
            reputationFactionID = 72,
          },
          restrictions = {
            side = 2,
            lvl = 60,
          },
          markers = {},
          itemID = 18777,
        },
        {
          sourceID = "att-3",
          type = "reputation_vendor",
          priority = 97,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1415,
              labels = {
                enUS = "东部王国",
                zhCN = "东部王国",
              },
            },
            {
              kind = "zone",
              refID = 1424,
              labels = {
                enUS = "希尔斯布莱德丘陵",
                zhCN = "希尔斯布莱德丘陵",
              },
            },
            {
              kind = "npc",
              refID = 2357,
              labels = {
                enUS = "Merideth Carlson",
                zhCN = "Merideth Carlson",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 72,
              standing = "EXALTED",
              factionName = {
                enUS = "暴风城",
                zhCN = "暴风城",
              },
            },
          },
          npc = {
            id = 2357,
            nameEn = "Merideth Carlson",
            nameZh = nil,
            titleEn = "Horse Breeder",
            nameZhGap = true,
            locations = {
              1415,
              1424,
            },
            faction = "alliance",
            reputationFactionID = 72,
          },
          restrictions = {
            side = 2,
            lvl = 60,
          },
          markers = {},
          itemID = 18777,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-23238"] = {
      status = "unverified",
      ids = {
        mountJournalID = 94,
        itemIDs = {
          18786,
        },
      },
      identity = {
        names = {
          enUS = "Swift Brown Ram",
          zhCN = "迅捷棕山羊",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1415,
              labels = {
                enUS = "东部王国",
                zhCN = "东部王国",
              },
            },
            {
              kind = "zone",
              refID = 1426,
              labels = {
                enUS = "丹莫罗",
                zhCN = "丹莫罗",
              },
            },
            {
              kind = "npc",
              refID = 1261,
              labels = {
                enUS = "Veron Amberstill",
                zhCN = "Veron Amberstill",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 47,
              standing = "EXALTED",
              factionName = {
                enUS = "铁炉堡",
                zhCN = "铁炉堡",
              },
            },
          },
          npc = {
            id = 1261,
            nameEn = "Veron Amberstill",
            nameZh = nil,
            titleEn = "Ram Breeder",
            nameZhGap = true,
            locations = {
              1415,
              1426,
            },
            faction = "alliance",
            reputationFactionID = 47,
          },
          restrictions = {
            side = 2,
            lvl = 60,
          },
          markers = {},
          itemID = 18786,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-23239"] = {
      status = "unverified",
      ids = {
        mountJournalID = 95,
        itemIDs = {
          18787,
        },
      },
      identity = {
        names = {
          enUS = "Swift Gray Ram",
          zhCN = "迅捷灰山羊",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1415,
              labels = {
                enUS = "东部王国",
                zhCN = "东部王国",
              },
            },
            {
              kind = "zone",
              refID = 1426,
              labels = {
                enUS = "丹莫罗",
                zhCN = "丹莫罗",
              },
            },
            {
              kind = "npc",
              refID = 1261,
              labels = {
                enUS = "Veron Amberstill",
                zhCN = "Veron Amberstill",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 47,
              standing = "EXALTED",
              factionName = {
                enUS = "铁炉堡",
                zhCN = "铁炉堡",
              },
            },
          },
          npc = {
            id = 1261,
            nameEn = "Veron Amberstill",
            nameZh = nil,
            titleEn = "Ram Breeder",
            nameZhGap = true,
            locations = {
              1415,
              1426,
            },
            faction = "alliance",
            reputationFactionID = 47,
          },
          restrictions = {
            side = 2,
            lvl = 60,
          },
          markers = {},
          itemID = 18787,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-23240"] = {
      status = "unverified",
      ids = {
        mountJournalID = 96,
        itemIDs = {
          18785,
        },
      },
      identity = {
        names = {
          enUS = "Swift White Ram",
          zhCN = "迅捷白山羊",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1415,
              labels = {
                enUS = "东部王国",
                zhCN = "东部王国",
              },
            },
            {
              kind = "zone",
              refID = 1426,
              labels = {
                enUS = "丹莫罗",
                zhCN = "丹莫罗",
              },
            },
            {
              kind = "npc",
              refID = 1261,
              labels = {
                enUS = "Veron Amberstill",
                zhCN = "Veron Amberstill",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 47,
              standing = "EXALTED",
              factionName = {
                enUS = "铁炉堡",
                zhCN = "铁炉堡",
              },
            },
          },
          npc = {
            id = 1261,
            nameEn = "Veron Amberstill",
            nameZh = nil,
            titleEn = "Ram Breeder",
            nameZhGap = true,
            locations = {
              1415,
              1426,
            },
            faction = "alliance",
            reputationFactionID = 47,
          },
          restrictions = {
            side = 2,
            lvl = 60,
          },
          markers = {},
          itemID = 18785,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-23241"] = {
      status = "unverified",
      ids = {
        mountJournalID = 97,
        itemIDs = {
          18788,
        },
      },
      identity = {
        names = {
          enUS = "Swift Blue Raptor",
          zhCN = "迅捷蓝色迅猛龙",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "horde",
          path = {
            {
              kind = "zone",
              refID = 1414,
              labels = {
                enUS = "卡利姆多",
                zhCN = "卡利姆多",
              },
            },
            {
              kind = "zone",
              refID = 1411,
              labels = {
                enUS = "杜隆塔尔",
                zhCN = "杜隆塔尔",
              },
            },
            {
              kind = "npc",
              refID = 7952,
              labels = {
                enUS = "Zjolnir",
                zhCN = "Zjolnir",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 530,
              standing = "EXALTED",
              factionName = {
                enUS = "暗矛巨魔",
                zhCN = "暗矛巨魔",
              },
            },
          },
          npc = {
            id = 7952,
            nameEn = "Zjolnir",
            nameZh = nil,
            titleEn = "Raptor Handler",
            nameZhGap = true,
            locations = {
              1414,
              1411,
            },
            faction = "horde",
            reputationFactionID = 530,
          },
          restrictions = {
            side = 1,
            lvl = 60,
          },
          markers = {},
          itemID = 18788,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-23242"] = {
      status = "unverified",
      ids = {
        mountJournalID = 98,
        itemIDs = {
          18789,
        },
      },
      identity = {
        names = {
          enUS = "Swift Olive Raptor",
          zhCN = "迅捷绿色迅猛龙",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "horde",
          path = {
            {
              kind = "zone",
              refID = 1414,
              labels = {
                enUS = "卡利姆多",
                zhCN = "卡利姆多",
              },
            },
            {
              kind = "zone",
              refID = 1411,
              labels = {
                enUS = "杜隆塔尔",
                zhCN = "杜隆塔尔",
              },
            },
            {
              kind = "npc",
              refID = 7952,
              labels = {
                enUS = "Zjolnir",
                zhCN = "Zjolnir",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 530,
              standing = "EXALTED",
              factionName = {
                enUS = "暗矛巨魔",
                zhCN = "暗矛巨魔",
              },
            },
          },
          npc = {
            id = 7952,
            nameEn = "Zjolnir",
            nameZh = nil,
            titleEn = "Raptor Handler",
            nameZhGap = true,
            locations = {
              1414,
              1411,
            },
            faction = "horde",
            reputationFactionID = 530,
          },
          restrictions = {
            side = 1,
            lvl = 60,
          },
          markers = {},
          itemID = 18789,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-23243"] = {
      status = "unverified",
      ids = {
        mountJournalID = 99,
        itemIDs = {
          18790,
        },
      },
      identity = {
        names = {
          enUS = "Swift Orange Raptor",
          zhCN = "迅捷橙色迅猛龙",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "horde",
          path = {
            {
              kind = "zone",
              refID = 1414,
              labels = {
                enUS = "卡利姆多",
                zhCN = "卡利姆多",
              },
            },
            {
              kind = "zone",
              refID = 1411,
              labels = {
                enUS = "杜隆塔尔",
                zhCN = "杜隆塔尔",
              },
            },
            {
              kind = "npc",
              refID = 7952,
              labels = {
                enUS = "Zjolnir",
                zhCN = "Zjolnir",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 530,
              standing = "EXALTED",
              factionName = {
                enUS = "暗矛巨魔",
                zhCN = "暗矛巨魔",
              },
            },
          },
          npc = {
            id = 7952,
            nameEn = "Zjolnir",
            nameZh = nil,
            titleEn = "Raptor Handler",
            nameZhGap = true,
            locations = {
              1414,
              1411,
            },
            faction = "horde",
            reputationFactionID = 530,
          },
          restrictions = {
            side = 1,
            lvl = 60,
          },
          markers = {},
          itemID = 18790,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-23246"] = {
      status = "unverified",
      ids = {
        mountJournalID = 100,
        itemIDs = {
          18791,
        },
      },
      identity = {
        names = {
          enUS = "Purple Skeletal Warhorse",
          zhCN = "紫色骷髅战马",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "horde",
          path = {
            {
              kind = "zone",
              refID = 1415,
              labels = {
                enUS = "东部王国",
                zhCN = "东部王国",
              },
            },
            {
              kind = "zone",
              refID = 1420,
              labels = {
                enUS = "提瑞斯法林地",
                zhCN = "提瑞斯法林地",
              },
            },
            {
              kind = "npc",
              refID = 4731,
              labels = {
                enUS = "Zachariah Post",
                zhCN = "Zachariah Post",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 68,
              standing = "EXALTED",
              factionName = {
                enUS = "幽暗城",
                zhCN = "幽暗城",
              },
            },
          },
          npc = {
            id = 4731,
            nameEn = "Zachariah Post",
            nameZh = nil,
            titleEn = "Undead Horse Merchant",
            nameZhGap = true,
            locations = {
              1415,
              1420,
            },
            faction = "horde",
            reputationFactionID = 68,
          },
          restrictions = {
            side = 1,
            lvl = 60,
            requireSkill = 554,
          },
          markers = {},
          itemID = 18791,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-23247"] = {
      status = "unverified",
      ids = {
        mountJournalID = 101,
        itemIDs = {
          18793,
        },
      },
      identity = {
        names = {
          enUS = "Great White Kodo",
          zhCN = "迅捷白色科多兽",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "horde",
          path = {
            {
              kind = "zone",
              refID = 1414,
              labels = {
                enUS = "卡利姆多",
                zhCN = "卡利姆多",
              },
            },
            {
              kind = "zone",
              refID = 1412,
              labels = {
                enUS = "莫高雷",
                zhCN = "莫高雷",
              },
            },
            {
              kind = "npc",
              refID = 3685,
              labels = {
                enUS = "Harb Clawhoof",
                zhCN = "Harb Clawhoof",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 81,
              standing = "EXALTED",
              factionName = {
                enUS = "雷霆崖",
                zhCN = "雷霆崖",
              },
            },
          },
          npc = {
            id = 3685,
            nameEn = "Harb Clawhoof",
            nameZh = nil,
            titleEn = "Kodo Mounts",
            nameZhGap = true,
            locations = {
              1414,
              1412,
            },
            faction = "horde",
            reputationFactionID = 81,
          },
          restrictions = {
            side = 1,
            lvl = 60,
          },
          markers = {},
          itemID = 18793,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-23248"] = {
      status = "unverified",
      ids = {
        mountJournalID = 102,
        itemIDs = {
          18795,
        },
      },
      identity = {
        names = {
          enUS = "Great Gray Kodo",
          zhCN = "大型灰色科多兽",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "horde",
          path = {
            {
              kind = "zone",
              refID = 1414,
              labels = {
                enUS = "卡利姆多",
                zhCN = "卡利姆多",
              },
            },
            {
              kind = "zone",
              refID = 1412,
              labels = {
                enUS = "莫高雷",
                zhCN = "莫高雷",
              },
            },
            {
              kind = "npc",
              refID = 3685,
              labels = {
                enUS = "Harb Clawhoof",
                zhCN = "Harb Clawhoof",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 81,
              standing = "EXALTED",
              factionName = {
                enUS = "雷霆崖",
                zhCN = "雷霆崖",
              },
            },
          },
          npc = {
            id = 3685,
            nameEn = "Harb Clawhoof",
            nameZh = nil,
            titleEn = "Kodo Mounts",
            nameZhGap = true,
            locations = {
              1414,
              1412,
            },
            faction = "horde",
            reputationFactionID = 81,
          },
          restrictions = {
            side = 1,
            lvl = 60,
          },
          markers = {},
          itemID = 18795,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-23249"] = {
      status = "unverified",
      ids = {
        mountJournalID = 103,
        itemIDs = {
          18794,
        },
      },
      identity = {
        names = {
          enUS = "Great Brown Kodo",
          zhCN = "大型棕色科多兽",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "horde",
          path = {
            {
              kind = "zone",
              refID = 1414,
              labels = {
                enUS = "卡利姆多",
                zhCN = "卡利姆多",
              },
            },
            {
              kind = "zone",
              refID = 1412,
              labels = {
                enUS = "莫高雷",
                zhCN = "莫高雷",
              },
            },
            {
              kind = "npc",
              refID = 3685,
              labels = {
                enUS = "Harb Clawhoof",
                zhCN = "Harb Clawhoof",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 81,
              standing = "EXALTED",
              factionName = {
                enUS = "雷霆崖",
                zhCN = "雷霆崖",
              },
            },
          },
          npc = {
            id = 3685,
            nameEn = "Harb Clawhoof",
            nameZh = nil,
            titleEn = "Kodo Mounts",
            nameZhGap = true,
            locations = {
              1414,
              1412,
            },
            faction = "horde",
            reputationFactionID = 81,
          },
          restrictions = {
            side = 1,
            lvl = 60,
          },
          markers = {},
          itemID = 18794,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-23250"] = {
      status = "unverified",
      ids = {
        mountJournalID = 104,
        itemIDs = {
          18796,
        },
      },
      identity = {
        names = {
          enUS = "Swift Brown Wolf",
          zhCN = "迅捷棕狼",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "horde",
          path = {
            {
              kind = "zone",
              refID = 1414,
              labels = {
                enUS = "卡利姆多",
                zhCN = "卡利姆多",
              },
            },
            {
              kind = "zone",
              refID = 1454,
              labels = {
                enUS = "奥格瑞玛",
                zhCN = "奥格瑞玛",
              },
            },
            {
              kind = "npc",
              refID = 3362,
              labels = {
                enUS = "Ogunaro Wolfrunner",
                zhCN = "Ogunaro Wolfrunner",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 76,
              standing = "EXALTED",
              factionName = {
                enUS = "奥格瑞玛",
                zhCN = "奥格瑞玛",
              },
            },
          },
          npc = {
            id = 3362,
            nameEn = "Ogunaro Wolfrunner",
            nameZh = nil,
            titleEn = "Kennel Master",
            nameZhGap = true,
            locations = {
              1414,
              1454,
            },
            faction = "horde",
            reputationFactionID = 76,
          },
          restrictions = {
            side = 1,
            lvl = 60,
          },
          markers = {},
          itemID = 18796,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-23251"] = {
      status = "unverified",
      ids = {
        mountJournalID = 105,
        itemIDs = {
          18797,
        },
      },
      identity = {
        names = {
          enUS = "Swift Timber Wolf",
          zhCN = "迅捷森林狼",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "horde",
          path = {
            {
              kind = "zone",
              refID = 1414,
              labels = {
                enUS = "卡利姆多",
                zhCN = "卡利姆多",
              },
            },
            {
              kind = "zone",
              refID = 1454,
              labels = {
                enUS = "奥格瑞玛",
                zhCN = "奥格瑞玛",
              },
            },
            {
              kind = "npc",
              refID = 3362,
              labels = {
                enUS = "Ogunaro Wolfrunner",
                zhCN = "Ogunaro Wolfrunner",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 76,
              standing = "EXALTED",
              factionName = {
                enUS = "奥格瑞玛",
                zhCN = "奥格瑞玛",
              },
            },
          },
          npc = {
            id = 3362,
            nameEn = "Ogunaro Wolfrunner",
            nameZh = nil,
            titleEn = "Kennel Master",
            nameZhGap = true,
            locations = {
              1414,
              1454,
            },
            faction = "horde",
            reputationFactionID = 76,
          },
          restrictions = {
            side = 1,
            lvl = 60,
          },
          markers = {},
          itemID = 18797,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-23252"] = {
      status = "unverified",
      ids = {
        mountJournalID = 106,
        itemIDs = {
          18798,
        },
      },
      identity = {
        names = {
          enUS = "Swift Gray Wolf",
          zhCN = "迅捷灰狼",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "horde",
          path = {
            {
              kind = "zone",
              refID = 1414,
              labels = {
                enUS = "卡利姆多",
                zhCN = "卡利姆多",
              },
            },
            {
              kind = "zone",
              refID = 1454,
              labels = {
                enUS = "奥格瑞玛",
                zhCN = "奥格瑞玛",
              },
            },
            {
              kind = "npc",
              refID = 3362,
              labels = {
                enUS = "Ogunaro Wolfrunner",
                zhCN = "Ogunaro Wolfrunner",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 76,
              standing = "EXALTED",
              factionName = {
                enUS = "奥格瑞玛",
                zhCN = "奥格瑞玛",
              },
            },
          },
          npc = {
            id = 3362,
            nameEn = "Ogunaro Wolfrunner",
            nameZh = nil,
            titleEn = "Kennel Master",
            nameZhGap = true,
            locations = {
              1414,
              1454,
            },
            faction = "horde",
            reputationFactionID = 76,
          },
          restrictions = {
            side = 1,
            lvl = 60,
          },
          markers = {},
          itemID = 18798,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-23338"] = {
      status = "unverified",
      ids = {
        mountJournalID = 107,
        itemIDs = {
          18902,
        },
      },
      identity = {
        names = {
          enUS = "Swift Stormsaber",
          zhCN = "迅捷雷刃豹",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1414,
              labels = {
                enUS = "卡利姆多",
                zhCN = "卡利姆多",
              },
            },
            {
              kind = "zone",
              refID = 1457,
              labels = {
                enUS = "达纳苏斯",
                zhCN = "达纳苏斯",
              },
            },
            {
              kind = "npc",
              refID = 4730,
              labels = {
                enUS = "Lelanai",
                zhCN = "Lelanai",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 69,
              standing = "EXALTED",
              factionName = {
                enUS = "达纳苏斯",
                zhCN = "达纳苏斯",
              },
            },
          },
          npc = {
            id = 4730,
            nameEn = "Lelanai",
            nameZh = nil,
            titleEn = "Saber Handler",
            nameZhGap = true,
            locations = {
              1414,
              1457,
            },
            faction = "alliance",
            reputationFactionID = 69,
          },
          restrictions = {
            side = 2,
            lvl = 60,
          },
          markers = {},
          itemID = 18902,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-23509"] = {
      status = "unverified",
      ids = {
        mountJournalID = 108,
        itemIDs = {
          19029,
        },
      },
      identity = {
        names = {
          enUS = "Frostwolf Howler",
          zhCN = "霜狼嗥叫者",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "pvp_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "horde",
          path = {
            {
              kind = "zone",
              refID = 1459,
              labels = {
                enUS = "奥特兰克山谷",
                zhCN = "奥特兰克山谷",
              },
            },
            {
              kind = "npc",
              refID = 13218,
              labels = {
                enUS = "Grunnda Wolfheart",
                zhCN = "Grunnda Wolfheart",
              },
            },
          },
          requirements = {},
          npc = {
            id = 13218,
            nameEn = "Grunnda Wolfheart",
            nameZh = nil,
            titleEn = "Frostwolf Supply Officer",
            nameZhGap = true,
            locations = {
              1459,
            },
            faction = "horde",
          },
          restrictions = {
            side = 1,
            lvl = 60,
          },
          markers = {},
          itemID = 19029,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-23510"] = {
      status = "unverified",
      ids = {
        mountJournalID = 109,
        itemIDs = {
          19030,
        },
      },
      identity = {
        names = {
          enUS = "Stormpike Battle Charger",
          zhCN = "雷矛军用坐骑",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "pvp_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1459,
              labels = {
                enUS = "奥特兰克山谷",
                zhCN = "奥特兰克山谷",
              },
            },
            {
              kind = "npc",
              refID = 13216,
              labels = {
                enUS = "Gaelden Hammersmith",
                zhCN = "Gaelden Hammersmith",
              },
            },
          },
          requirements = {},
          npc = {
            id = 13216,
            nameEn = "Gaelden Hammersmith",
            nameZh = nil,
            titleEn = "Stormpike Supply Officer",
            nameZhGap = true,
            locations = {
              1459,
            },
            faction = "alliance",
          },
          restrictions = {
            side = 2,
            lvl = 60,
          },
          markers = {},
          itemID = 19030,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-64659"] = {
      status = "unverified",
      ids = {
        mountJournalID = 311,
        itemIDs = {
          46102,
        },
      },
      identity = {
        names = {
          enUS = "Venomhide Ravasaur",
          zhCN = "毒皮暴掠龙",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "horde",
          path = {
            {
              kind = "zone",
              refID = 1414,
              labels = {
                enUS = "卡利姆多",
                zhCN = "卡利姆多",
              },
            },
            {
              kind = "zone",
              refID = 1449,
              labels = {
                enUS = "安戈洛环形山",
                zhCN = "安戈洛环形山",
              },
            },
            {
              kind = "npc",
              refID = 11701,
              labels = {
                enUS = "Mor'vek",
                zhCN = "Mor'vek",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 630,
              standing = "EXALTED",
              factionName = {
                enUS = "暴掠龙训练师",
                zhCN = "暴掠龙训练师",
              },
            },
          },
          npc = {
            id = 11701,
            nameEn = "Mor'vek",
            nameZh = nil,
            titleEn = "Ravasaur Trainers",
            nameZhGap = true,
            locations = {
              1414,
              1449,
            },
            faction = "horde",
            reputationFactionID = 630,
          },
          restrictions = {
            side = 1,
            lvl = 60,
          },
          markers = {},
          itemID = 46102,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-1277336"] = {
      status = "unverified",
      ids = {
        mountJournalID = 2920,
        itemIDs = {
          265840,
        },
      },
      identity = {
        names = {
          enUS = "Purple Skeletal Horse",
          zhCN = "紫色骷髅战马",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "quest",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "neutral",
          path = {
            {
              kind = "quest",
              refID = 99211,
              labels = {
                enUS = "An Epic Ride (Undead)",
                zhCN = "An Epic Ride (Undead)",
              },
            },
          },
          requirements = {
            questID = 99211,
          },
          restrictions = {
            races = {
              5,
            },
            lvl = 60,
            requireSkill = 554,
          },
          markers = {},
          itemID = 265840,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-1279399"] = {
      status = "unverified",
      ids = {
        mountJournalID = 2923,
      },
      identity = {
        names = {
          enUS = "Summon Warhorse",
          zhCN = "召唤战马",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "quest",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "neutral",
          path = {
            {
              kind = "zone",
              refID = 1415,
              labels = {
                enUS = "东部王国",
                zhCN = "东部王国",
              },
            },
            {
              kind = "zone",
              refID = 1420,
              labels = {
                enUS = "提瑞斯法林地",
                zhCN = "提瑞斯法林地",
              },
            },
            {
              kind = "quest",
              refID = 94971,
              labels = {
                enUS = "A Paladin's Steed",
                zhCN = "A Paladin's Steed",
              },
            },
          },
          requirements = {
            questID = 94971,
          },
          restrictions = {
            races = {
              5,
            },
            classes = {
              2,
            },
          },
          markers = {},
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-1286011"] = {
      status = "unverified",
      ids = {
        mountJournalID = 2952,
        itemIDs = {
          269671,
        },
      },
      identity = {
        names = {
          enUS = "Swift Empyrean Galestrider",
          zhCN = "迅捷苍穹疾风陆行鸟",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "neutral",
          path = {
            {
              kind = "zone",
              refID = 2521,
              labels = {
                enUS = "泽风岛",
                zhCN = "泽风岛",
              },
            },
            {
              kind = "npc",
              refID = 265756,
              labels = {
                enUS = "Genn Fairweather",
                zhCN = "Genn Fairweather",
              },
            },
          },
          requirements = {},
          npc = {
            id = 265756,
            nameEn = "Genn Fairweather",
            nameZh = nil,
            nameZhGap = true,
            locations = {
              2521,
            },
            faction = "neutral",
          },
          restrictions = {
            lvl = 60,
          },
          markers = {},
          itemID = 269671,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-1286022"] = {
      status = "unverified",
      ids = {
        mountJournalID = 2954,
        itemIDs = {
          269678,
        },
      },
      identity = {
        names = {
          enUS = "Swift Stormy Galestrider",
          zhCN = "迅捷风暴疾风陆行鸟",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "neutral",
          path = {
            {
              kind = "zone",
              refID = 2521,
              labels = {
                enUS = "泽风岛",
                zhCN = "泽风岛",
              },
            },
            {
              kind = "npc",
              refID = 265756,
              labels = {
                enUS = "Genn Fairweather",
                zhCN = "Genn Fairweather",
              },
            },
          },
          requirements = {},
          npc = {
            id = 265756,
            nameEn = "Genn Fairweather",
            nameZh = nil,
            nameZhGap = true,
            locations = {
              2521,
            },
            faction = "neutral",
          },
          restrictions = {
            lvl = 60,
          },
          markers = {},
          itemID = 269678,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-1286024"] = {
      status = "unverified",
      ids = {
        mountJournalID = 2955,
        itemIDs = {
          269681,
        },
      },
      identity = {
        names = {
          enUS = "Empyrean Galestrider",
          zhCN = "苍穹疾风陆行鸟",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "neutral",
          path = {
            {
              kind = "zone",
              refID = 2521,
              labels = {
                enUS = "泽风岛",
                zhCN = "泽风岛",
              },
            },
            {
              kind = "npc",
              refID = 265756,
              labels = {
                enUS = "Genn Fairweather",
                zhCN = "Genn Fairweather",
              },
            },
          },
          requirements = {},
          npc = {
            id = 265756,
            nameEn = "Genn Fairweather",
            nameZh = nil,
            nameZhGap = true,
            locations = {
              2521,
            },
            faction = "neutral",
          },
          restrictions = {
            lvl = 40,
          },
          markers = {},
          itemID = 269681,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-1286026"] = {
      status = "unverified",
      ids = {
        mountJournalID = 2958,
        itemIDs = {
          269683,
        },
      },
      identity = {
        names = {
          enUS = "Stormy Galestrider",
          zhCN = "风暴疾风陆行鸟",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "neutral",
          path = {
            {
              kind = "zone",
              refID = 2521,
              labels = {
                enUS = "泽风岛",
                zhCN = "泽风岛",
              },
            },
            {
              kind = "npc",
              refID = 265756,
              labels = {
                enUS = "Genn Fairweather",
                zhCN = "Genn Fairweather",
              },
            },
          },
          requirements = {},
          npc = {
            id = 265756,
            nameEn = "Genn Fairweather",
            nameZh = nil,
            nameZhGap = true,
            locations = {
              2521,
            },
            faction = "neutral",
          },
          restrictions = {
            lvl = 40,
          },
          markers = {},
          itemID = 269683,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-1294897"] = {
      status = "unverified",
      ids = {
        mountJournalID = 2995,
        itemIDs = {
          274706,
        },
      },
      identity = {
        names = {
          enUS = "Striped Dawnsaber",
          zhCN = "条纹晨刃豹",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "zone",
              refID = 1414,
              labels = {
                enUS = "卡利姆多",
                zhCN = "卡利姆多",
              },
            },
            {
              kind = "zone",
              refID = 1457,
              labels = {
                enUS = "达纳苏斯",
                zhCN = "达纳苏斯",
              },
            },
            {
              kind = "npc",
              refID = 4730,
              labels = {
                enUS = "Lelanai",
                zhCN = "Lelanai",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 69,
              standing = "EXALTED",
              factionName = {
                enUS = "达纳苏斯",
                zhCN = "达纳苏斯",
              },
            },
          },
          npc = {
            id = 4730,
            nameEn = "Lelanai",
            nameZh = nil,
            titleEn = "Saber Handler",
            nameZhGap = true,
            locations = {
              1414,
              1457,
            },
            faction = "alliance",
            reputationFactionID = 69,
          },
          restrictions = {
            side = 2,
            lvl = 40,
          },
          markers = {
            awp = 16001,
          },
          itemID = 274706,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-1295387"] = {
      status = "unverified",
      ids = {
        mountJournalID = 2996,
        itemIDs = {
          274799,
        },
      },
      identity = {
        names = {
          enUS = "Ochre Skeletal Warhorse",
          zhCN = "赭色骷髅战马",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "horde",
          path = {
            {
              kind = "zone",
              refID = 1415,
              labels = {
                enUS = "东部王国",
                zhCN = "东部王国",
              },
            },
            {
              kind = "zone",
              refID = 1420,
              labels = {
                enUS = "提瑞斯法林地",
                zhCN = "提瑞斯法林地",
              },
            },
            {
              kind = "npc",
              refID = 4731,
              labels = {
                enUS = "Zachariah Post",
                zhCN = "Zachariah Post",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 68,
              standing = "EXALTED",
              factionName = {
                enUS = "幽暗城",
                zhCN = "幽暗城",
              },
            },
          },
          npc = {
            id = 4731,
            nameEn = "Zachariah Post",
            nameZh = nil,
            titleEn = "Undead Horse Merchant",
            nameZhGap = true,
            locations = {
              1415,
              1420,
            },
            faction = "horde",
            reputationFactionID = 68,
          },
          restrictions = {
            side = 1,
            lvl = 60,
            requireSkill = 554,
          },
          markers = {
            awp = 16001,
          },
          itemID = 274799,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-1295678"] = {
      status = "unverified",
      ids = {
        mountJournalID = 2997,
        itemIDs = {
          274930,
        },
      },
      identity = {
        names = {
          enUS = "Umber Galestrider",
          zhCN = "赭色疾风陆行鸟",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "neutral",
          path = {
            {
              kind = "zone",
              refID = 2521,
              labels = {
                enUS = "泽风岛",
                zhCN = "泽风岛",
              },
            },
            {
              kind = "npc",
              refID = 265756,
              labels = {
                enUS = "Genn Fairweather",
                zhCN = "Genn Fairweather",
              },
            },
          },
          requirements = {},
          npc = {
            id = 265756,
            nameEn = "Genn Fairweather",
            nameZh = nil,
            nameZhGap = true,
            locations = {
              2521,
            },
            faction = "neutral",
          },
          restrictions = {
            lvl = 40,
          },
          markers = {},
          itemID = 274930,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-1295683"] = {
      status = "unverified",
      ids = {
        mountJournalID = 2998,
        itemIDs = {
          274933,
        },
      },
      identity = {
        names = {
          enUS = "Swift Umber Galestrider",
          zhCN = "迅捷赭色疾风陆行鸟",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "neutral",
          path = {
            {
              kind = "zone",
              refID = 2521,
              labels = {
                enUS = "泽风岛",
                zhCN = "泽风岛",
              },
            },
            {
              kind = "npc",
              refID = 265756,
              labels = {
                enUS = "Genn Fairweather",
                zhCN = "Genn Fairweather",
              },
            },
          },
          requirements = {},
          npc = {
            id = 265756,
            nameEn = "Genn Fairweather",
            nameZh = nil,
            nameZhGap = true,
            locations = {
              2521,
            },
            faction = "neutral",
          },
          restrictions = {
            lvl = 60,
          },
          markers = {},
          itemID = 274933,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-1296534"] = {
      status = "unverified",
      ids = {
        mountJournalID = 3001,
      },
      identity = {
        names = {
          enUS = "Summon Forsaken Charger",
          zhCN = "召唤被遗忘者战马",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "quest",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "neutral",
          path = {
            {
              kind = "instance",
              refID = 246,
              labels = {
                enUS = "Scholomance",
                zhCN = "Scholomance",
              },
            },
            {
              kind = "quest",
              refID = 97185,
              labels = {
                enUS = "Justice and Retribution",
                zhCN = "Justice and Retribution",
              },
            },
          },
          requirements = {
            questID = 97185,
          },
          restrictions = {
            races = {
              5,
            },
            classes = {
              2,
            },
          },
          markers = {},
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-1298450"] = {
      status = "unverified",
      ids = {
        mountJournalID = 3037,
        itemIDs = {
          275993,
        },
      },
      identity = {
        names = {
          enUS = "White Kodo",
          zhCN = "白色科多兽",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "horde",
          path = {
            {
              kind = "zone",
              refID = 1414,
              labels = {
                enUS = "卡利姆多",
                zhCN = "卡利姆多",
              },
            },
            {
              kind = "zone",
              refID = 1412,
              labels = {
                enUS = "莫高雷",
                zhCN = "莫高雷",
              },
            },
            {
              kind = "npc",
              refID = 3685,
              labels = {
                enUS = "Harb Clawhoof",
                zhCN = "Harb Clawhoof",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 81,
              standing = "EXALTED",
              factionName = {
                enUS = "雷霆崖",
                zhCN = "雷霆崖",
              },
            },
          },
          npc = {
            id = 3685,
            nameEn = "Harb Clawhoof",
            nameZh = nil,
            titleEn = "Kodo Mounts",
            nameZhGap = true,
            locations = {
              1414,
              1412,
            },
            faction = "horde",
            reputationFactionID = 81,
          },
          restrictions = {
            side = 1,
            lvl = 40,
          },
          markers = {
            awp = 16001,
          },
          itemID = 275993,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-1298496"] = {
      status = "unverified",
      ids = {
        mountJournalID = 3038,
        itemIDs = {
          276063,
        },
      },
      identity = {
        names = {
          enUS = "Black Skeletal Horse",
          zhCN = "黑色骸骨军马",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "horde",
          path = {
            {
              kind = "zone",
              refID = 1415,
              labels = {
                enUS = "东部王国",
                zhCN = "东部王国",
              },
            },
            {
              kind = "zone",
              refID = 1420,
              labels = {
                enUS = "提瑞斯法林地",
                zhCN = "提瑞斯法林地",
              },
            },
            {
              kind = "npc",
              refID = 4731,
              labels = {
                enUS = "Zachariah Post",
                zhCN = "Zachariah Post",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 68,
              standing = "EXALTED",
              factionName = {
                enUS = "幽暗城",
                zhCN = "幽暗城",
              },
            },
          },
          npc = {
            id = 4731,
            nameEn = "Zachariah Post",
            nameZh = nil,
            titleEn = "Undead Horse Merchant",
            nameZhGap = true,
            locations = {
              1415,
              1420,
            },
            faction = "horde",
            reputationFactionID = 68,
          },
          restrictions = {
            side = 1,
            lvl = 40,
            requireSkill = 554,
          },
          markers = {
            awp = 16001,
          },
          itemID = 276063,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-1301636"] = {
      status = "unverified",
      ids = {
        mountJournalID = 3067,
        itemIDs = {
          262766,
        },
      },
      identity = {
        names = {
          enUS = "Pack Kodo",
          zhCN = "载货科多兽",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "alliance",
          path = {
            {
              kind = "npc",
              refID = 256736,
              labels = {
                enUS = "Huey Sunnydale",
                zhCN = "Huey Sunnydale",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 2586,
              standing = "EXALTED",
              factionName = {
                enUS = "艾泽拉斯贸易局",
                zhCN = "艾泽拉斯贸易局",
              },
            },
            costs = {
              {
                type = "currency",
                currencyID = 3402,
                amount = 6000,
              },
            },
          },
          npc = {
            id = 256736,
            nameEn = "Huey Sunnydale",
            nameZh = nil,
            titleEn = "Mule Handler",
            nameZhGap = true,
            locations = {},
            faction = "alliance",
            reputationFactionID = 2586,
          },
          restrictions = {
            side = 2,
            lvl = 60,
          },
          markers = {},
          itemID = 262766,
        },
        {
          sourceID = "att-2",
          type = "reputation_vendor",
          priority = 98,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "horde",
          path = {
            {
              kind = "npc",
              refID = 256400,
              labels = {
                enUS = "Okamache",
                zhCN = "Okamache",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 2587,
              standing = "EXALTED",
              factionName = {
                enUS = "杜隆塔尔补给后勤部",
                zhCN = "杜隆塔尔补给后勤部",
              },
            },
            costs = {
              {
                type = "currency",
                currencyID = 3402,
                amount = 6000,
              },
            },
          },
          npc = {
            id = 256400,
            nameEn = "Okamache",
            nameZh = nil,
            titleEn = "Kodo Handler",
            nameZhGap = true,
            locations = {},
            faction = "horde",
            reputationFactionID = 2587,
          },
          restrictions = {
            side = 1,
            lvl = 60,
          },
          markers = {},
          itemID = 262766,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-1302661"] = {
      status = "verified",
      ids = {
        mountJournalID = 3085,
        itemIDs = {
          277718,
        },
      },
      identity = {
        names = {
          enUS = "Spectral Bear",
          zhCN = "鬼灵熊",
        },
      },
      sources = {
        {
          sourceID = "forever-legacy-spectral-bear",
          type = "legacy_reward",
          priority = 100,
          active = true,
          availability = "unknown",
          evidence = "https://wow.blizzard.cn/news/24307383/",
          path = {
            {
              kind = "custom",
              labels = {
                enUS = "Legacy Reward Track",
                zhCN = "传承奖励路线",
              },
            },
          },
        },
      },
      primarySourceID = "forever-legacy-spectral-bear",
    },
    ["forever-1303075"] = {
      status = "unverified",
      ids = {
        mountJournalID = 3089,
        itemIDs = {
          277960,
        },
      },
      identity = {
        names = {
          enUS = "Lavender Kodo",
          zhCN = "淡紫色科多兽",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "horde",
          path = {
            {
              kind = "zone",
              refID = 1414,
              labels = {
                enUS = "卡利姆多",
                zhCN = "卡利姆多",
              },
            },
            {
              kind = "zone",
              refID = 1442,
              labels = {
                enUS = "石爪山脉",
                zhCN = "石爪山脉",
              },
            },
            {
              kind = "npc",
              refID = 269152,
              labels = {
                enUS = "Tylana Clawhoof",
                zhCN = "Tylana Clawhoof",
              },
            },
          },
          requirements = {},
          npc = {
            id = 269152,
            nameEn = "Tylana Clawhoof",
            nameZh = nil,
            titleEn = "Kodo Mounts",
            nameZhGap = true,
            locations = {
              1414,
              1442,
            },
            faction = "horde",
          },
          restrictions = {
            side = 1,
            lvl = 40,
          },
          markers = {},
          itemID = 277960,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-1309208"] = {
      status = "verified",
      ids = {
        mountJournalID = 3111,
        itemIDs = {
          280544,
        },
      },
      identity = {
        names = {
          enUS = "Cerulean Prideclaw",
          zhCN = "天蓝傲爪",
        },
      },
      sources = {
        {
          sourceID = "cn-heroic",
          type = "china_exclusive",
          region = "CN",
          channel = "bundle",
          priority = 100,
          active = true,
          availability = "unknown",
          evidence = "https://wow.blizzard.cn/forever/",
          path = {
            {
              kind = "custom",
              labels = {
                zhCN = "天裔英雄礼包",
                enUS = "Heroic Pack",
              },
            },
          },
        },
        {
          sourceID = "cn-epic",
          type = "china_exclusive",
          region = "CN",
          channel = "bundle",
          priority = 100,
          active = true,
          availability = "unknown",
          evidence = "https://wow.blizzard.cn/forever/",
          path = {
            {
              kind = "custom",
              labels = {
                zhCN = "天裔史诗礼包",
                enUS = "Epic Pack",
              },
            },
          },
        },
      },
      primarySourceID = "cn-heroic",
    },
    ["forever-1309271"] = {
      status = "unverified",
      ids = {
        mountJournalID = 3117,
        itemIDs = {
          280579,
        },
      },
      identity = {
        names = {
          enUS = "Gray Warden Saber Mount",
          zhCN = "灰色典狱官刃豹坐骑",
        },
      },
      sources = {
        {
          sourceID = "att-1",
          type = "reputation_vendor",
          priority = 99,
          active = true,
          availability = "unknown",
          evidence = "ATT",
          faction = "neutral",
          path = {
            {
              kind = "zone",
              refID = 1414,
              labels = {
                enUS = "卡利姆多",
                zhCN = "卡利姆多",
              },
            },
            {
              kind = "zone",
              refID = 1452,
              labels = {
                enUS = "冬泉谷",
                zhCN = "冬泉谷",
              },
            },
            {
              kind = "npc",
              refID = 266861,
              labels = {
                enUS = "Nelanna Keeneye",
                zhCN = "Nelanna Keeneye",
              },
            },
          },
          requirements = {
            reputation = {
              factionID = 2819,
              standing = "EXALTED",
              factionName = {
                enUS = "守望者",
                zhCN = "守望者",
              },
            },
            costs = {
              {
                type = "money",
                amountCopper = 2000000,
              },
            },
          },
          npc = {
            id = 266861,
            nameEn = "Nelanna Keeneye",
            nameZh = nil,
            titleEn = "Quartermaster",
            nameZhGap = true,
            locations = {
              1414,
              1452,
            },
            faction = "neutral",
            reputationFactionID = 2819,
          },
          restrictions = {},
          markers = {},
          itemID = 280579,
        },
      },
      primarySourceID = "att-1",
    },
    ["forever-1309405"] = {
      status = "verified",
      ids = {
        mountJournalID = 3130,
        itemIDs = {
          280611,
        },
      },
      identity = {
        names = {
          enUS = "Veteran Adventurer's Loyal Companion",
          zhCN = "资深冒险者的忠诚伙伴",
        },
      },
      sources = {
        {
          sourceID = "cn-epic",
          type = "china_exclusive",
          region = "CN",
          channel = "bundle",
          priority = 100,
          active = true,
          availability = "unknown",
          evidence = "https://wow.blizzard.cn/forever/",
          path = {
            {
              kind = "custom",
              labels = {
                zhCN = "天裔史诗礼包",
                enUS = "Epic Pack",
              },
            },
          },
        },
      },
      primarySourceID = "cn-epic",
    },
  },
  mountKeyBySpellID = {
    [458] = "forever-458",
    [470] = "forever-470",
    [472] = "forever-472",
    [578] = "forever-578",
    [580] = "forever-580",
    [5784] = "forever-5784",
    [6648] = "forever-6648",
    [6653] = "forever-6653",
    [6654] = "forever-6654",
    [6777] = "forever-6777",
    [6898] = "forever-6898",
    [6899] = "forever-6899",
    [8394] = "forever-8394",
    [8395] = "forever-8395",
    [10789] = "forever-10789",
    [10793] = "forever-10793",
    [10796] = "forever-10796",
    [10799] = "forever-10799",
    [10873] = "forever-10873",
    [10969] = "forever-10969",
    [13819] = "forever-13819",
    [17229] = "forever-17229",
    [17453] = "forever-17453",
    [17454] = "forever-17454",
    [17462] = "forever-17462",
    [17463] = "forever-17463",
    [17464] = "forever-17464",
    [17465] = "forever-17465",
    [17481] = "forever-17481",
    [18989] = "forever-18989",
    [18990] = "forever-18990",
    [22717] = "forever-22717",
    [22718] = "forever-22718",
    [22719] = "forever-22719",
    [22720] = "forever-22720",
    [22721] = "forever-22721",
    [22722] = "forever-22722",
    [22723] = "forever-22723",
    [22724] = "forever-22724",
    [23161] = "forever-23161",
    [23214] = "forever-23214",
    [23219] = "forever-23219",
    [23221] = "forever-23221",
    [23222] = "forever-23222",
    [23223] = "forever-23223",
    [23225] = "forever-23225",
    [23227] = "forever-23227",
    [23228] = "forever-23228",
    [23229] = "forever-23229",
    [23238] = "forever-23238",
    [23239] = "forever-23239",
    [23240] = "forever-23240",
    [23241] = "forever-23241",
    [23242] = "forever-23242",
    [23243] = "forever-23243",
    [23246] = "forever-23246",
    [23247] = "forever-23247",
    [23248] = "forever-23248",
    [23249] = "forever-23249",
    [23250] = "forever-23250",
    [23251] = "forever-23251",
    [23252] = "forever-23252",
    [23338] = "forever-23338",
    [23509] = "forever-23509",
    [23510] = "forever-23510",
    [64659] = "forever-64659",
    [1277336] = "forever-1277336",
    [1279399] = "forever-1279399",
    [1286011] = "forever-1286011",
    [1286022] = "forever-1286022",
    [1286024] = "forever-1286024",
    [1286026] = "forever-1286026",
    [1294897] = "forever-1294897",
    [1295387] = "forever-1295387",
    [1295678] = "forever-1295678",
    [1295683] = "forever-1295683",
    [1296534] = "forever-1296534",
    [1298450] = "forever-1298450",
    [1298496] = "forever-1298496",
    [1301636] = "forever-1301636",
    [1302661] = "forever-1302661",
    [1303075] = "forever-1303075",
    [1309208] = "forever-1309208",
    [1309271] = "forever-1309271",
    [1309405] = "forever-1309405",
  },
}
