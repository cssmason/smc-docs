# SMC

SMC（Security Management Console）的用詞。中文給人看、寫在畫面和文件；英文用在程式、契約和測試。一個意思只用一個詞，別的說法列在「不用」。

每個功能的規格核定時，把它用到的新詞加進來。現在只有第一個功能「網路區域樹與資料範圍」的詞，而且那份規格還是草稿。

## Language

### 區域與資料範圍

**區域（zone）**:
網路依信任程度和位置分成的一塊。區域排成一棵樹，資料和規則掛在區域上。
_Avoid_: 分區、網域、site、segment

**區域樹（zone tree）**:
全部區域和它們的上下層關係。
_Avoid_: 階層、topology

**資料範圍（data scope）**:
一個使用者被允許看到的區域：指派給他的區域，加上它們底下的全部區域。
_Avoid_: 權限範圍、可視範圍、tenant

**指派（zone scope grant）**:
把一個區域交給一個使用者，讓它進入那個人的資料範圍。
_Avoid_: 授權（那是指權限）、分享

**環境範圍（scope filter）**:
使用者現在選來看的區域，只能在自己的資料範圍內。頂部列的切換就是它。
_Avoid_: 全域篩選、視角

**網段（network segment）**:
一段位址，寫成 CIDR，屬於一個區域。
_Avoid_: 子網、subnet、IP range

**位址空間（address space）**:
位址不會重複的一個範圍。同一個網段在兩個位址空間是兩個網段。
_Avoid_: VRF、routing domain

**對外、內網（internet-facing、intranet）**:
區域從網際網路到不到得了。
_Avoid_: 外網、DMZ（DMZ 是一個區域的名字，不是這個屬性）

**環境（environment）**:
區域在哪一種地方：地端（on-premises）、雲端（cloud）、OT。
_Avoid_: 平台、站點

**停用（retired）**:
區域不再使用，但留著：掛在上面的資料還在，不能再掛新的。
_Avoid_: 刪除、封存、disabled
