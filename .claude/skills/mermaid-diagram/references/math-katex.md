# KaTeX Math Syntax for Mermaid Diagrams

Load this file when the diagram content involves mathematical notation — formulas, Greek letters, subscripts, superscripts, fractions, or matrices.

Mermaid supports KaTeX (v10.9.0+) for math rendering in flowcharts and sequence diagrams.

## When to Use

- **Use math** when the diagram is for technical or academic audiences and precision matters
- **Use plain text** when the diagram is for general audiences or when math adds clutter without improving clarity
- **Default rule:** if the user's request contains mathematical notation, equations, or Greek symbols, use KaTeX automatically

## Core Syntax Rules

1. **Wrap math in `$$` delimiters** inside quoted strings:

   ```mermaid
   A["$$x^2$$"] -->|"$$\sqrt{x+3}$$"| B("$$\frac{1}{2}$$")
   ```

2. **Node labels with math MUST be quoted**:

   ```mermaid
   scaledDot["$$\text{softmax}\left(\frac{QK^T}{\sqrt{d_k}}\right)V$$"]
   ```

3. **Mix text and math** by placing `$$` only around the math portion:

   ```mermaid
   layer1["Linear Layer $$W_1 x + b_1$$"]
   ```

4. **Use `\text{}`** for non-math text inside a `$$` block:

   ```mermaid
   node["$$\text{Attention}(Q, K, V)$$"]
   ```

## Common Patterns

| Concept | KaTeX Syntax | Renders As |
|---------|-------------|------------|
| Subscript | `$$W_Q$$` | W_Q |
| Superscript | `$$x^2$$` | x² |
| Fraction | `$$\frac{QK^T}{\sqrt{d_k}}$$` | QK^T / √d_k |
| Greek letters | `$$\alpha, \beta, \gamma$$` | α, β, γ |
| Square root | `$$\sqrt{d_k}$$` | √d_k |
| Summation | `$$\sum_{i=1}^{n} x_i$$` | Σxᵢ |
| Matrix | `$$\begin{bmatrix} a & b \\ c & d \end{bmatrix}$$` | 2×2 matrix |
| Softmax | `$$\text{softmax}(z_i)$$` | softmax(zᵢ) |
| Norm | `$$\|\|x\|\|_2$$` | ‖x‖₂ |
| Hat/tilde | `$$\hat{y}, \tilde{x}$$` | ŷ, x̃ |

## Example: Attention Mechanism

```mermaid
flowchart TD
    Q["$$Q \in \mathbb{R}^{n \times d_k}$$"]
    K["$$K \in \mathbb{R}^{n \times d_k}$$"]
    V["$$V \in \mathbb{R}^{n \times d_v}$$"]
    scores["$$\frac{QK^T}{\sqrt{d_k}}$$"]
    softmax["$$\text{softmax}(\cdot)$$"]
    output["$$\text{Attention}(Q,K,V)$$"]

    Q --> scores
    K --> scores
    scores --> softmax
    softmax --> weighted["$$\alpha V$$"]
    V --> weighted
    weighted --> output
```

## Gotchas

- `$$` delimiters must be **inside quoted strings** — unquoted `$$` breaks parsing
- Backslashes in KaTeX (`\frac`, `\sqrt`) work normally inside Mermaid strings
- Very long formulas may overflow node boxes — break with `\\` (KaTeX newline) or simplify
- **Always verify rendering with `mmdc`** — some KaTeX expressions may not render in all environments
- Supported only in **flowcharts** and **sequence diagrams** — not in class or state diagrams
