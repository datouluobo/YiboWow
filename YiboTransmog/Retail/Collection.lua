local _, Addon = ...
local Collection = Addon.Collection

Collection.EVENTS = {
    "PLAYER_ENTERING_WORLD", "PLAYER_LEVEL_UP",
    "TRANSMOG_COLLECTION_SOURCE_ADDED", "TRANSMOG_COLLECTION_SOURCE_REMOVED",
    "TRANSMOG_COLLECTION_UPDATED", "TRANSMOG_COSMETIC_COLLECTION_SOURCE_ADDED",
    "GET_ITEM_INFO_RECEIVED", "ITEM_DATA_LOAD_RESULT",
}

local function ReadableClassID(id)
    return (type(issecretvalue) ~= "function" or not issecretvalue(id)) and type(id) == "number" and id > 0
end

local function PlayerClass()
    local ok, _, _, classID = pcall(UnitClass, "player")
    if ok and ReadableClassID(classID) then return classID end
end

local function ReadFilter(native)
    if not native then return nil end
    local ok, classID = pcall(native.GetClassFilter)
    if ok and ReadableClassID(classID) then return classID end
end

local previousFlags = Collection.GetCurrentCharacterFlags
function Collection:GetCurrentCharacterFlags(sourceID)
    local playerClass = PlayerClass()
    if playerClass and playerClass == ReadFilter(C_TransmogCollection) then
        return previousFlags(self, sourceID)
    end
end

local function ReadClass(native, classID, categories)
    if native.GetClassFilter() ~= classID then native.SetClassFilter(classID) end
    if native.GetClassFilter() ~= classID then return nil end
    local results = {}
    for _, categoryID in ipairs(categories) do
        local rows, reason = Collection:GetCategoryAppearances(categoryID)
        if reason == "error" or reason == "missing" then return nil end
        if rows and #rows > 0 then results[categoryID] = rows end
    end
    return next(results) and results or nil
end

local function RestoreFilter(native, original)
    if native.GetClassFilter() ~= original then native.SetClassFilter(original) end
    return native.GetClassFilter() == original
end

local function Merge(job, lists, isPlayerClass)
    for _, categoryID in ipairs(job.categories) do
        for _, entry in ipairs(lists[categoryID] or {}) do
            local row = job.byVisual[entry.visualID]
            if not row then
                row = entry
                if not isPlayerClass then row.isCollected, row.isUsable = false, false end
                row.categoryID = categoryID
                job.byVisual[entry.visualID] = row
            else
                row.categoryID = math.min(row.categoryID, categoryID)
                if isPlayerClass then
                    if entry.isCollected == true then row.isCollected = true end
                    if entry.isUsable == true then row.isUsable = true end
                end
            end
        end
    end
end

local function CategoryLists(byVisual)
    local lists = {}
    for _, row in pairs(byVisual) do
        local category = lists[row.categoryID] or {}
        category[#category + 1] = row
        lists[row.categoryID] = category
    end
    return lists
end

local function FrameShown(frame)
    return frame and frame.IsShown and frame:IsShown()
end

local function IsBusy()
    return (InCombatLockdown and InCombatLockdown()) or FrameShown(WardrobeCollectionFrame)
        or FrameShown(TransmogFrame) or FrameShown(WardrobeFrame)
end

local function ReadClassIDs()
    local ids = C_SpecializationInfo and C_SpecializationInfo.GetAllClassIDs
    local ok, classes = pcall(ids)
    if not ok or type(classes) ~= "table" or #classes ~= #Addon.Rules:GetClasses() then return nil end
    local seen = {}
    for _, classID in ipairs(classes) do
        if not ReadableClassID(classID) or seen[classID] then return nil end
        seen[classID] = true
    end
    return classes, seen
end

function Collection:GetScanProgress()
    return self.scan and (self.scan.next - 1) or 0, self.scan and #self.scan.classes or 0
end

-- Use the documented wardrobe class selector outside the wardrobe, one class
-- per timer tick. The prior selection is restored before yielding or merging.
function Collection:ReadAccountLists(complete)
    local native = C_TransmogCollection
    local classes, seen = ReadClassIDs()
    local playerClass = PlayerClass()
    if not native or type(native.SetClassFilter) ~= "function" or type(native.GetClassFilter) ~= "function"
        or not classes or not playerClass or not seen[playerClass] then
        complete(nil, "class-api")
        return
    end
    local order = { playerClass }
    for _, classID in ipairs(classes) do
        if classID ~= playerClass then order[#order + 1] = classID end
    end
    local job = { classes = order, categories = self:GetCategoryIDs(), next = 1, attempts = 0, byVisual = {} }
    self.scan = job

    local function Finish(lists, reason)
        self.scan = nil
        complete(lists, reason)
    end

    local function Step()
        if IsBusy() then self:After(1, Step); return end
        if native.IsSearchDBLoading and native.IsSearchDBLoading() then self:After(1, Step); return end
        local original = ReadFilter(native)
        if not original then Finish(nil, "class-filter"); return end
        self.lastSweepReadAt = Addon:Now()
        local success, lists = pcall(ReadClass, native, job.classes[job.next], job.categories)
        local restored, matched = pcall(RestoreFilter, native, original)
        if not restored or not matched then Finish(nil, "class-filter-restore"); return end
        if not success or not lists then
            job.attempts = job.attempts + 1
            if job.attempts < 3 then self:After(1, Step) else Finish(nil, "class-list") end
            return
        end
        Merge(job, lists, job.next == 1)
        job.attempts = 0
        job.next = job.next + 1
        if job.next > #job.classes then Finish(CategoryLists(job.byVisual)); return end
        Addon.Messages:Fire(Addon.MESSAGE.INDEX_PROGRESS, { done = job.next - 1, total = #job.classes })
        self:After(0, Step)
    end
    self:After(0, Step)
end
