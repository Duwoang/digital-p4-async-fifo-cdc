# Diagram sources (TikZ)

Same style and tools as `digital-p1-rtl-cpu9` (`common.tex` holds the shared styles):

```bash
cd docs/diagrams_src
xelatex block_diagram.tex && pdftoppm -png -r 170 -singlefile block_diagram.pdf ../block_diagram
```
