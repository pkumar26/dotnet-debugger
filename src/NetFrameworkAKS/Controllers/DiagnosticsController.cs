using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Linq;
using System.Reflection;
using System.Web.Mvc;

namespace NetFrameworkAKS.Controllers
{
    public class DiagnosticsController : Controller
    {
        // GET: Diagnostics
        public ActionResult Index()
        {
            var diagnostics = new
            {
                MachineName = Environment.MachineName,
                OSVersion = Environment.OSVersion.ToString(),
                ProcessorCount = Environment.ProcessorCount,
                CLRVersion = Environment.Version.ToString(),
                WorkingSet = $"{Environment.WorkingSet / 1024 / 1024} MB",
                SystemDirectory = Environment.SystemDirectory,
                CurrentDirectory = Environment.CurrentDirectory,
                TickCount = Environment.TickCount,
                UserName = Environment.UserName,
                UserDomainName = Environment.UserDomainName,
                Is64BitOperatingSystem = Environment.Is64BitOperatingSystem,
                Is64BitProcess = Environment.Is64BitProcess
            };

            ViewBag.Diagnostics = diagnostics;
            ViewBag.AssemblyLocation = Assembly.GetExecutingAssembly().Location;
            ViewBag.EnvironmentVariables = GetEnvironmentVariables();
            
            return View();
        }

        // GET: Diagnostics/Health
        public JsonResult Health()
        {
            return Json(new
            {
                status = "healthy",
                timestamp = DateTime.UtcNow,
                machine = Environment.MachineName,
                uptime = TimeSpan.FromMilliseconds(Environment.TickCount).ToString()
            }, JsonRequestBehavior.AllowGet);
        }

        // GET: Diagnostics/Memory
        public JsonResult Memory()
        {
            var process = Process.GetCurrentProcess();
            
            return Json(new
            {
                workingSet = process.WorkingSet64,
                privateMemory = process.PrivateMemorySize64,
                virtualMemory = process.VirtualMemorySize64,
                pagedMemory = process.PagedMemorySize64,
                gcTotalMemory = GC.GetTotalMemory(false)
            }, JsonRequestBehavior.AllowGet);
        }

        // GET: Diagnostics/SimulateCrash
        public ActionResult SimulateCrash(string type = "exception")
        {
            // This action helps test debugging scenarios
            switch (type.ToLower())
            {
                case "exception":
                    throw new InvalidOperationException("Simulated exception for debugging purposes");
                
                case "nullref":
                    string nullString = null;
                    return Content(nullString.ToString()); // Will throw NullReferenceException
                
                case "stackoverflow":
                    return SimulateCrash("stackoverflow"); // Recursive call
                
                default:
                    return Content($"Unknown crash type: {type}");
            }
        }

        private Dictionary<string, string> GetEnvironmentVariables()
        {
            var variables = new Dictionary<string, string>();
            
            foreach (var key in Environment.GetEnvironmentVariables().Keys)
            {
                var value = Environment.GetEnvironmentVariable(key.ToString());
                if (!string.IsNullOrEmpty(value))
                {
                    variables[key.ToString()] = value;
                }
            }
            
            return variables.OrderBy(x => x.Key).ToDictionary(x => x.Key, x => x.Value);
        }
    }
}
