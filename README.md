# 出海欧盟的可持续证据中台 · 可部署版

一个纯前端的单页原型：品牌填写证据 → 系统做证据分级、法规映射、五维评分 → 输出研判报告，可导出 PDF / DPP JSON。
本目录是「可以直接上线」的版本，无需构建、无需依赖，上传即可访问。

## 目录结构

```
deploy/
├── index.html          # 页面本体（所有逻辑在页面内）
├── assets/             # 背景与照片墙用到的图片
│   ├── img_34ddf6d1.jpg
│   ├── img_5685b93f.jpg
│   ├── img_d0c2895f.jpg
│   └── img_226130e3.jpg
├── README.md           # 本文件
└── supabase_schema.sql # 将来接后端用的数据库草案（可选）
```

## 本地预览

- 双击 `index.html` 即可（图片用相对路径，必须和 `assets/` 放在一起）；
- 或在本目录执行 `python -m http.server 8000`，访问 `http://localhost:8000`。

## 方式一：GitHub Pages（免费，推荐学生/作品集）

1. 注册 GitHub，新建一个公开仓库（例如 `sustainable-evidence`）；
2. 把本目录的**全部内容**（`index.html` + `assets/`）上传到仓库根目录：

   ```bash
   git init
   git add .
   git commit -m "init"
   git branch -M main
   git remote add origin https://github.com/<你的用户名>/sustainable-evidence.git
   git push -u origin main
   ```

   也可以直接在网页上拖拽上传，注意保持 `assets/` 目录结构。

3. 仓库 → **Settings → Pages** → Source 选 `Deploy from a branch` → Branch 选 `main`、目录 `/ (root)` → Save；
4. 1–2 分钟后访问：`https://<你的用户名>.github.io/sustainable-evidence/`

> 只要文件名是 `index.html`，就不需要额外配置路由。

## 方式二：Netlify（最快，30 秒）

1. 打开 <https://app.netlify.com/drop>；
2. 把整个 `deploy` 文件夹拖进页面；
3. 得到形如 `https://xxx-xxx.netlify.app` 的地址，可在 Site settings 里改站点名。

## 方式三：Vercel / Cloudflare Pages

- **Vercel**：New Project → 导入仓库 → Framework 选 `Other`，Build Command 留空，Output Directory 填 `.` → Deploy。
- **Cloudflare Pages**：Create project → 连接仓库，Build command 留空，Build output directory 填 `/`。

两者都自动配 HTTPS。

## 自定义域名与国内访问

- 域名：任意注册商购买（约 50–100 元/年），在托管平台绑定，按提示加 CNAME/A 记录；
- **备案**：服务器在境内或用国内 CDN，域名必须完成 ICP 备案（约 1–3 周）；GitHub Pages / Netlify / Vercel 无需备案，但国内访问速度不稳定，答辩现场建议提前打开或本地留一份；
- 若主要面向国内用户，建议后续上阿里云/腾讯云 + 备案，或使用国内对象存储放静态资源。

## 这个版本能做什么 / 不能做什么

能：

- 填写品牌、证据、运营数据、声明、客群；
- 编号格式校验、证据分级（A/B/C/D）、法规状态推导、五维评分与雷达图；
- 生成研判报告、打印导出 PDF、导出 DPP JSON；
- 载入之禾 / UMA WANG 示例；
- 操作记录（审计日志演示）。

不能（需要后端，见下节）：

- 保存数据：刷新即清空；
- 真实上传文件：只在浏览器里登记，不落库；
- 账号与权限：所有访问者看到的是同一个页面；
- 服务端评分与防篡改；
- 官方认证库联网核验、PDF/OCR 解析。

## 接后端的最小接口清单

| 接口 | 作用 |
| --- | --- |
| `POST /projects` | 创建项目，返回 project_id |
| `POST /projects/:id/evidence` | 上传文件（转对象存储）+ 认证编号 |
| `POST /projects/:id/evaluate` | 服务端评分，返回四分数、缺口、路线图 |
| `GET /projects/:id/report` | 生成并下载 PDF |
| `GET /projects/:id/audit` | 拉取操作日志 |

数据库草案见 `supabase_schema.sql`（Supabase / Postgres）。评分逻辑可以先把 `index.html` 里的 `compute()` 原样搬到服务端，跑通再重构。

## 素材说明

`assets/` 里的四张图来自设计参考拼贴（Pinterest 风格），仅作课堂演示与视觉样例；正式对外展示建议替换为自有拍摄素材（布料、样衣、工厂），只需替换同名文件。

## 常见问题

- **图片不显示**：`assets/` 没有和 `index.html` 一起上传，或目录名被改成大写（Linux 服务器区分大小写）。
- **中文文件名**：部署前务必把入口文件命名为 `index.html`，避免 URL 编码问题。
- **导出 PDF 是空白/错位**：用 Chrome / Edge 打印，纸张选 A4、边距默认；页面已写好 `@media print`，装饰会被自动隐藏。
- **报告里出现「—」**：说明没点「生成综合研判」，先点按钮再导出。
