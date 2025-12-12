using System;
using System.Diagnostics;
using System.Web.Mvc;

namespace NetFrameworkAKS.Controllers
{
    public class HomeController : Controller
    {
        // GET: Home
        public ActionResult Index()
        {
            ViewBag.Title = "AKS Windows Container - Home";
            ViewBag.Message = "Welcome to .NET Framework on AKS Windows Containers!";
            ViewBag.HostName = Environment.MachineName;
            ViewBag.Framework = Environment.Version.ToString();
            ViewBag.Timestamp = DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss");
            
            return View();
        }

        // GET: Home/About
        public ActionResult About()
        {
            ViewBag.Title = "About This Application";
            ViewBag.Message = "This is a sample .NET Framework application designed for debugging in AKS Windows containers.";
            
            return View();
        }

        // GET: Home/TestBreakpoint
        public ActionResult TestBreakpoint(string value)
        {
            // Set a breakpoint on the next line to test remote debugging
            var result = ProcessValue(value);
            
            ViewBag.Title = "Breakpoint Test";
            ViewBag.Input = value ?? "No value provided";
            ViewBag.Output = result;
            
            return View();
        }

        private string ProcessValue(string input)
        {
            if (string.IsNullOrEmpty(input))
            {
                return "Default value processed";
            }

            // Complex processing to demonstrate stepping through code
            var upper = input.ToUpper();
            var reversed = ReverseString(upper);
            var timestamp = DateTime.Now.Ticks;
            
            return $"{reversed} - Processed at {timestamp}";
        }

        private string ReverseString(string str)
        {
            char[] charArray = str.ToCharArray();
            Array.Reverse(charArray);
            return new string(charArray);
        }
    }
}
