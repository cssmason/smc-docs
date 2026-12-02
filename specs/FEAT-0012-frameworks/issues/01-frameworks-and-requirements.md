# 01: 框架和條文

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** FEAT-0011 的票 01（`compliance` 的第一批資料表、權限和角色的 migration）；FEAT-0002 的票 01（資料範圍）；FEAT-0002〈平台要先做的事〉第 2 項（`If-Match`）；FEAT-0004 的票 03（角色的對應）；稽核的那一條等 FEAT-0003 的票 01。只動 smc-backend。

**What to build:** 一套成組的要求是一個框架，底下是條文，條文可以有上下層。內建一個外部標準的編號（只有編號，沒有標題）。管理的人可以建框架、建和改條文、從試算表整批貼上條文、讓不再用的框架退役。有讀取權限的人都看得到，照樹的順序列出來。對應在票 02：這張票做完，每條條文的控制項數都是 0。

## 不能動的

- 契約：只實作 `listFrameworks`、`createFramework`、`getFramework`、`updateFramework`、`retireFramework`、`listFrameworkRequirements`、`createFrameworkRequirement`、`getFrameworkRequirement`、`updateFrameworkRequirement`、`deleteFrameworkRequirement`、`importFrameworkRequirements`；不改契約。
- 內建的框架照 `spec.md`〈內建的框架〉：97 筆，93 筆沒有標題。**不要替它們寫標題，也不要從任何地方抄標題進 migration。**
- 這幾張表不受區域管轄，沒有 `zone_id`、沒有 row policy。
- 同一層的順序照 `spec.md`〈條文〉：編號裡的數字照大小比。順序和各種數量查的時候算，不另外存。
- 整批貼上不是全收就是全不收；只加不減；沒給的欄位不清掉原本的值。
- 退役的框架留著、讀得到，不能改；沒有恢復，也沒有刪除框架。
- 角色包含哪些權限以 `security/authorization.md`〈內建的角色〉為準，由 `core` 的 migration 放進資料庫。

## Backend

- [ ] AC-0012-01 權限：migration 之後，平台管理者和規則核准人多 `compliance:admin`；資安人員和唯讀沒有。
- [ ] AC-0012-02 內建的框架：migration 之後有一個 `iso-27001-2022`，`kind` 是 `standard`、`isBuiltIn` 是 `true`、`requirementCount` 是 97。最上層四筆（`A.5`、`A.6`、`A.7`、`A.8`）有規格寫的那四個標題；底下 `A.5.1` 到 `A.5.37`、`A.6.1` 到 `A.6.8`、`A.7.1` 到 `A.7.14`、`A.8.1` 到 `A.8.34` 各在對的分組底下，93 筆都沒有 `title`。
- [ ] AC-0012-03 `createFramework`：回 201 和 `ETag`；`status` 是 `active`、`isBuiltIn` 是 `false`、三個數都是 0。代碼已經有人用（退役的框架的也算）回 409 `framework.code-taken`；代碼不合契約回 400。
- [ ] AC-0012-04 `listFrameworks`、`getFramework`：照代碼排、可以分頁；`kind`、`status` 兩個篩選，沒給 `status` 時只有 `active`；不存在的回 404 `framework.not-found`。沒有任何資料範圍、只有 `compliance:read` 的人也讀得到。
- [ ] AC-0012-05 `updateFramework`：改得了 `name`、`edition`、`kind`；`edition` 給 `null` 是清掉；帶 `code` 回 400。沒帶 `If-Match` 回 428，不是現在的版本回 412。
- [ ] AC-0012-06 `retireFramework`：回 200，`status` 是 `retired`，有 `retiredAt` 和 `retirementReason`；沒寫 `reason` 回 400。再退役一次回 200，版本沒有動。退役之後 `updateFramework`、`createFrameworkRequirement`、`updateFrameworkRequirement`、`deleteFrameworkRequirement`、`importFrameworkRequirements` 都回 409 `framework.retired`；讀的操作照常。
- [ ] AC-0012-07 `createFrameworkRequirement`：放得到最上層和另一條底下，`depth` 是對的。同一個框架裡已經有的編號回 409 `framework-requirement.code-taken`，只差全形半形或大小寫的也算；別的框架有同一個編號沒關係。上層不存在、在別的框架、或放了會超過五層，回 422 `framework-requirement.parent-invalid`。
- [ ] AC-0012-08 `listFrameworkRequirements` 的順序：建六條，`A.5`、`A.6`、`A.10` 在最上層，`A.5.1`、`A.5.2`、`A.5.10` 在 `A.5` 底下，建的先後打亂。回的順序是 `A.5`、`A.5.1`、`A.5.2`、`A.5.10`、`A.6`、`A.10`；每頁兩筆一頁一頁翻也是同一個順序。`q` 找編號或標題；`withinRequirementId` 只回那一條和它底下的。每一筆有 `depth`、`childCount`。別的框架的條文不在裡面。
- [ ] AC-0012-09 `updateFrameworkRequirement`：改得了 `code`、`title`、`note`；`title` 和 `note` 給 `null` 是清掉。`parentId` 給另一條是搬過去、給 `null` 是搬到最上層；搬到自己或自己底下的條文回 422 `framework-requirement.parent-invalid`。`If-Match` 照 API-50。用別的框架的 `frameworkId` 去改回 404 `framework-requirement.not-found`。
- [ ] AC-0012-10 `deleteFrameworkRequirement`：回 204，之後讀不到。底下還有條文回 409 `framework-requirement.has-children`。`If-Match` 照 API-50。
- [ ] AC-0012-11 `importFrameworkRequirements`：三列，一列是新的編號、一列是已經有的編號加新的標題、一列和現在完全一樣，回 `createdCount` 1、`updatedCount` 1、`unchangedCount` 1。已經有的那一列沒給 `note`，原本的說明還在。`parentCode` 指到同一批裡另一列的，收，而且不管兩列的先後。沒有出現在這一批的條文都還在。
- [ ] AC-0012-12 整批不收：同一個編號出現兩次（`framework-requirement.code-repeated`）、`parentCode` 哪裡都找不到（`framework-requirement.parent-not-found`）、收了會繞成一圈（`framework-requirement.parent-invalid`），各回 422 `framework-import.content-invalid`，`errors` 的 `pointer` 指到那一列的那一欄、`code` 照規格的表；兩個問題就有兩筆。被拒絕之後一列都沒有進去。超過 500 列回 400。
- [ ] AC-0012-13 稽核和權限：建立、修改、退役框架各交出一筆（種類 `framework`）；新增、修改、刪除條文各交出一筆（種類 `framework-requirement`，帶改前和改後）；整批貼上交出一筆，記在框架上，帶新增和改了哪些編號。被拒絕的不交出。十一個操作各有 401 和 403：資安人員（沒有 `compliance:admin`）七個寫的操作都是 403。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0012 smc-backend` 的輸出。
- 放內建框架的 migration：確認裡面只有編號和四個分組的標題。
- 樹的順序是怎麼算的（哪一句查詢），和它的單元測試。
