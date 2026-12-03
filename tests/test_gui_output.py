import base64,json,os,re,shutil,subprocess,tempfile,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]

@unittest.skipUnless(os.name=='nt','Windows PowerShell required')
class GuiOutputTests(unittest.TestCase):
    def run_child(self,body,mode='Update'):
        with tempfile.TemporaryDirectory(prefix='pcm gui 输出 ') as tmp:
            root=Path(tmp)
            shutil.copy2(ROOT/'GuiMessages.ps1',root/'GuiMessages.ps1')
            (root/'Check-Update.ps1').write_text(body,encoding='utf-8-sig')
            gui=(ROOT/'GUI.ps1').read_text(encoding='utf-8-sig')
            code=re.search(r"\$code=@'\r?\n(.*?)\r?\n'@",gui,re.S)[1]
            data=base64.b64encode(json.dumps(dict(Root=tmp,Game='',Mode=mode)).encode()).decode()
            code=code.replace('__DATA__',data)
            encoded=base64.b64encode(code.encode('utf-16-le')).decode()
            env=os.environ.copy();env.pop('PSModulePath',None)
            result=subprocess.run(['powershell.exe','-NoProfile','-NonInteractive','-OutputFormat','Text','-ExecutionPolicy','Bypass','-EncodedCommand',encoded],capture_output=True,env=env,timeout=20)
            return result.returncode,(result.stdout+result.stderr).decode('utf-8')
    def test_plain_chinese_no_duplicate_or_xml(self):
        code,text=self.run_child("Write-Progress -Activity '初始化' -Status '处理中'; Write-Host 'PASS: DLL, overlay and original backup verified.'; Write-Host 'No newer packaged release found. Current: v0.9.1-preview'")
        self.assertEqual(code,0,text)
        self.assertEqual(text.count('检查通过：'),1)
        self.assertIn('未发现比当前安装包更新',text)
        self.assertNotIn('CLIXML',text);self.assertNotIn('<Objs',text)
    def test_error_retains_failure_exit(self):
        code,text=self.run_child("throw 'Save and close PCM2026 first'")
        self.assertEqual(code,1);self.assertIn('游戏正在运行',text)
        self.assertNotIn('CLIXML',text)
