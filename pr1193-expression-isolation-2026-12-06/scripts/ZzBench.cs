using System.Diagnostics;
using System.Dynamic;
using Fleans.Application;
using Fleans.Infrastructure.Expressions;
using Fleans.Infrastructure.Scripts;
using Microsoft.Extensions.Logging.Abstractions;
using Microsoft.Extensions.Options;
namespace Fleans.Infrastructure.Tests;
[TestClass]
public class ZzBench
{
    [TestMethod]
    public void JsonCost()
    {
        dynamic v = new ExpandoObject(); for (int k = 1; k <= 10; k++) ((IDictionary<string, object?>)v)["step" + k] = (long)k; v.name = "x";
        for (int i = 0; i < 2000; i++) Once(v);
        var sw = Stopwatch.StartNew();
        for (int i = 0; i < 20000; i++) Once(v);
        Console.WriteLine($"json full request+response = {sw.Elapsed.TotalMilliseconds * 1000 / 20000:0}us");
        static void Once(ExpandoObject v)
        {
            var req = ExpressionHostProtocol.Request("script", "_context.step4 = 4", "csharp", v);
            var r = ExpressionHostProtocol.ReadRequest(req[4..]);
            var resp = ExpressionHostProtocol.Success(r.Variables);
            ExpressionHostProtocol.ReadResponse(resp[4..], ExpressionHostProtocol.ReadVariables);
        }
    }

    [TestMethod]
    public async Task Bench()
    {
        foreach (var procs in new[] { 1, 2, 4 })
        {
            using var pool = new ExpressionHostPool(
                Options.Create(new ExpressionIsolationOptions { Processes = procs }),
                Options.Create(new WorkflowVariablesOptions()), NullLogger<ExpressionHostPool>.Instance);
            var s = new IsolatedScriptExpressionExecutor(pool, new DynamicExpressoScriptExpressionExecutor());
            ExpandoObject V() { dynamic v = new ExpandoObject(); v.step1 = 1L; v.step2 = 2L; v.step3 = 3L; v.name = "x"; return v; }
            for (int i = 0; i < 500; i++) await s.Execute("_context.step4 = 4", V(), "csharp");
            var sw = Stopwatch.StartNew();
            for (int i = 0; i < 3000; i++) await s.Execute("_context.step4 = 4", V(), "csharp");
            var seq = sw.Elapsed.TotalMilliseconds / 3000;
            sw.Restart();
            await Task.WhenAll(Enumerable.Range(0, 16).Select(_ => Task.Run(async () => { for (int i = 0; i < 500; i++) await s.Execute("_context.step4 = 4", V(), "csharp"); })));
            Console.WriteLine($"procs={procs} seq={seq*1000:0}us/eval parallel={8000 / sw.Elapsed.TotalSeconds:0}/s");
        }
        var local = new DynamicExpressoScriptExpressionExecutor();
        var sw2 = Stopwatch.StartNew();
        await Task.WhenAll(Enumerable.Range(0, 16).Select(_ => Task.Run(async () => { for (int i = 0; i < 500; i++) { dynamic v = new ExpandoObject(); v.step1 = 1L; await local.Execute("_context.step4 = 4", v, "csharp"); } })));
        Console.WriteLine($"in-process parallel={8000 / sw2.Elapsed.TotalSeconds:0}/s");
    }
}
