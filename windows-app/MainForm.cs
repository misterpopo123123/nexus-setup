using System.Diagnostics;
using Microsoft.Web.WebView2.Core;
using Microsoft.Web.WebView2.WinForms;

namespace NEXUS.Windows;

internal sealed class MainForm : Form
{
    private const string AppUrl = "https://misterpopo123123.github.io/nexus-setup/";
    private const string AppHost = "misterpopo123123.github.io";
    private const string AppPath = "/nexus-setup/";
    private readonly WebView2 webView = new() { Dock = DockStyle.Fill };

    public MainForm()
    {
        Text = "NEXUS";
        Width = 1200;
        Height = 800;
        MinimumSize = new Size(640, 480);
        Controls.Add(webView);
        Load += async (_, _) => await InitializeWebViewAsync();
    }

    private async Task InitializeWebViewAsync()
    {
        try
        {
            var userDataFolder = Path.Combine(
                Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                "NEXUS",
                "WebView2");
            Directory.CreateDirectory(userDataFolder);

            var environment = await CoreWebView2Environment.CreateAsync(
                browserExecutableFolder: null,
                userDataFolder: userDataFolder);
            await webView.EnsureCoreWebView2Async(environment);

            webView.CoreWebView2.NavigationStarting += OnNavigationStarting;
            webView.CoreWebView2.NewWindowRequested += OnNewWindowRequested;
            webView.Source = new Uri(AppUrl);
        }
        catch (Exception)
        {
            MessageBox.Show(
                this,
                "NEXUS could not start. Check your internet connection and make sure the Microsoft Edge WebView2 Runtime is installed.",
                "NEXUS",
                MessageBoxButtons.OK,
                MessageBoxIcon.Error);
            Close();
        }
    }

    private void OnNavigationStarting(object? sender, CoreWebView2NavigationStartingEventArgs e)
    {
        if (Uri.TryCreate(e.Uri, UriKind.Absolute, out var uri) && IsAppUri(uri))
        {
            return;
        }

        e.Cancel = true;
        OpenExternalWebLink(e.Uri);
    }

    private void OnNewWindowRequested(object? sender, CoreWebView2NewWindowRequestedEventArgs e)
    {
        e.Handled = true;

        if (!Uri.TryCreate(e.Uri, UriKind.Absolute, out var uri))
        {
            return;
        }

        if (IsAppUri(uri))
        {
            webView.Source = uri;
            return;
        }

        OpenExternalWebLink(e.Uri);
    }

    private static bool IsAppUri(Uri uri) =>
        uri.Scheme.Equals(Uri.UriSchemeHttps, StringComparison.OrdinalIgnoreCase) &&
        uri.Host.Equals(AppHost, StringComparison.OrdinalIgnoreCase) &&
        uri.IsDefaultPort &&
        uri.AbsolutePath.StartsWith(AppPath, StringComparison.Ordinal);

    private void OpenExternalWebLink(string address)
    {
        if (!Uri.TryCreate(address, UriKind.Absolute, out var uri) ||
            (uri.Scheme != Uri.UriSchemeHttp && uri.Scheme != Uri.UriSchemeHttps))
        {
            return;
        }

        try
        {
            Process.Start(new ProcessStartInfo(uri.AbsoluteUri) { UseShellExecute = true });
        }
        catch (Exception)
        {
            MessageBox.Show(
                this,
                "Windows could not open this link in the system browser.",
                "NEXUS",
                MessageBoxButtons.OK,
                MessageBoxIcon.Warning);
        }
    }
}
