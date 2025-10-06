#property strict
// GoldRangeBreakout - Licensing check (fail-closed)

input string LicenseKey    = "EA-GRB-001-ABCD-1234"; // replace with buyer's key
input string ProductSKU    = "EA-GRB-001";
input string ApiBaseUrl    = "https://your-app.onrender.com"; // replace with your Render URL
input int    RecheckMinutes = 30;

datetime lastCheck = 0;
bool     license_ok = false;

bool CheckLicense()
{
   string account = IntegerToString((long)AccountInfoInteger(ACCOUNT_LOGIN));
   string hwid    = TerminalInfoString(TERMINAL_DATA_PATH); // simple fingerprint; optional

   // If you decide to hash hwid on the EA side, uncomment the next line:
   // hwid = IntegerToString(StringToInteger(IntegerToString(StringLen(hwid)))); // placeholder; implement your own

   string url = ApiBaseUrl + "/v1/check"
                + "?license_key=" + LicenseKey
                + "&account="     + account
                + "&sku="         + ProductSKU
                + "&hwid="        + hwid;

   char   result[];
   string headers;
   int    status = 0;

   ResetLastError();
   int res = WebRequest("GET", url, "", 7000, result, headers);
   if(res == -1)
   {
      Print("WebRequest error: ", GetLastError(), " (Did you allow the URL in Tools → Options → Expert Advisors?)");
      return false; // FAIL-CLOSED
   }

   string body = CharArrayToString(result);
   StringTrimRight(body);

   if(StringFind(body, "OK|") == 0)
   {
      Print("License OK: ", body);
      return true;
   }
   else
   {
      Print("License DENIED: ", body);
      return false;
   }
}

int OnInit()
{
   // First check (FAIL-CLOSED): if license invalid, abort initialization.
   license_ok = CheckLicense();
   if(!license_ok)
   {
      Print("License invalid. Initialization failed (fail-closed).");
      return(INIT_FAILED);
   }
   lastCheck = TimeCurrent();
   return(INIT_SUCCEEDED);
}

void OnTick()
{
   // Periodic re-check to catch revocations/expiry
   if((TimeCurrent() - lastCheck) >= RecheckMinutes*60)
   {
      bool now_ok = CheckLicense();
      if(!now_ok)
      {
         Print("License revoked/expired. Disabling EA (fail-closed).");
         ExpertRemove(); // stop the EA immediately
         return;
      }
      lastCheck = TimeCurrent();
   }

   // ... trading logic goes here ...
}
