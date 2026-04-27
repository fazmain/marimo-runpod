import marimo

__generated_with = "0.23.3"
app = marimo.App()


@app.cell
def _():
    import marimo as mo

    return (mo,)


@app.cell
def _():
    import marimo as mo
    import torch

    return mo, torch


@app.cell
def _(mo, torch):
    gpu_name = torch.cuda.get_device_name(0) if torch.cuda.is_available() else "No GPU"
    vram_gb = torch.cuda.get_device_properties(0).total_memory / 1e9 if torch.cuda.is_available() else 0
    mo.callout(mo.md(
        f"**GPU:** {gpu_name}  \n"
        f"**VRAM:** {vram_gb:.1f} GB  \n"
        f"**CUDA:** {torch.version.cuda}  \n"
        f"**PyTorch:** {torch.__version__}"
    ), kind="success")
    return


@app.cell
def _(mo, torch):
    import time

    size = 4096
    a = torch.randn(size, size, device="cuda")
    b = torch.randn(size, size, device="cuda")
    torch.matmul(a, b); torch.cuda.synchronize()  # warmup

    start = time.perf_counter()
    for _ in range(10):
        c = torch.matmul(a, b)
    torch.cuda.synchronize()
    elapsed = (time.perf_counter() - start) / 10

    tflops = (2 * size**3) / elapsed / 1e12
    mo.callout(mo.md(
        f"**{size}x{size} matmul:** {elapsed*1000:.1f} ms  \n"
        f"**Throughput:** {tflops:.1f} TFLOPS"
    ), kind="info")
    return


if __name__ == "__main__":
    app.run()
