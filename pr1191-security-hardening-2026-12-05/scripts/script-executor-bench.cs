using System.Diagnostics; using System.Dynamic;
using Fleans.Infrastructure.Scripts;
var ex = new DynamicExpressoScriptExpressionExecutor(TimeSpan.FromSeconds(10));
async Task Run(int conc, int total) {
  var sw = Stopwatch.StartNew(); int left = total;
  var lat = new System.Collections.Concurrent.ConcurrentBag<double>();
  await Task.WhenAll(Enumerable.Range(0, conc).Select(async _ => {
    while (Interlocked.Decrement(ref left) >= 0) {
      var v = new ExpandoObject(); ((IDictionary<string, object?>)v)["orderId"] = "abc"; ((IDictionary<string, object?>)v)["amount"] = 5;
      var t = Stopwatch.GetTimestamp();
      await ex.Execute("_context.step1 = 1", v, "csharp");
      lat.Add(Stopwatch.GetElapsedTime(t).TotalMilliseconds);
    }}));
  var a = lat.OrderBy(x => x).ToArray();
  Console.WriteLine($"conc={conc} total={total} {total / sw.Elapsed.TotalSeconds:F0}/s p50={a[a.Length/2]:F3}ms p99={a[(int)(a.Length*0.99)]:F3}ms");
}
await Run(8, 20000);
foreach (var c in new[] { 1, 8, 32, 128, 512 }) await Run(c, 300000);
