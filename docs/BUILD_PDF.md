# 实验报告导出

在仓库根目录执行。依赖 Pandoc、WeasyPrint、Pango 和 Noto Sans CJK SC 字体。

```bash
pandoc docs/REPORT.md -f gfm -t html5 --standalone --metadata lang=zh-CN \
  --metadata pagetitle='Lab 2 实验报告' -o docs/.report-render.html
python3 -m weasyprint -s docs/report.css docs/.report-render.html docs/Lab2_Report_teamxx.pdf
rm docs/.report-render.html
```

图由公开 Testbench 的 VCD 生成。复跑和重绘命令见 [交接文档](../HANDOFF.md)。组号确认后调整输出文件名。
