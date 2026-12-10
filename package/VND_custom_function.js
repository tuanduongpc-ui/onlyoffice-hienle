(function () {
    /**
     * Đọc số tiền thành chữ tiếng Việt. VD: =VND(1250000) → "Một triệu, hai trăm năm mươi nghìn đồng./."
     * @customfunction
     * @param {number} so Số tiền cần đọc.
     * @returns {string} Số tiền bằng chữ.
     */
    function VND(so) {
        var CHU_SO = ["không", "một", "hai", "ba", "bốn", "năm", "sáu", "bảy", "tám", "chín"];
        var HANG = ["", " nghìn", " triệu"];

        function docNhom(n, dayDu) {
            var tram = Math.floor(n / 100), chuc = Math.floor(n % 100 / 10), dv = n % 10, kq = [];
            if (dayDu || tram > 0) kq.push(CHU_SO[tram] + " trăm");
            if (chuc === 0) {
                if (dv > 0 && (dayDu || tram > 0)) kq.push("linh");
            } else if (chuc === 1) {
                kq.push("mười");
            } else {
                kq.push(CHU_SO[chuc] + " mươi");
            }
            if (dv > 0) {
                if (dv === 1 && chuc >= 2) kq.push("mốt");
                else if (dv === 5 && chuc >= 1) kq.push("lăm");
                else kq.push(CHU_SO[dv]);
            }
            return kq.join(" ");
        }

        function docSoNguyen(n) {
            if (n === 0) return "không";
            var nhom = [];
            while (n > 0) { nhom.push(n % 1000); n = Math.floor(n / 1000); }
            var kq = [];
            for (var i = nhom.length - 1; i >= 0; i--) {
                if (nhom[i] === 0) {
                    // nhom ty = 0 nhung co nghin ty tro len: van them chu "ty"
                    if (i % 3 === 0 && i > 0 && kq.length > 0 && !/tỷ$/.test(kq[kq.length - 1])) kq[kq.length - 1] += " tỷ";
                    continue;
                }
                var hang = (i % 3 === 0 && i > 0) ? " tỷ" : HANG[i % 3];
                kq.push(docNhom(nhom[i], i < nhom.length - 1) + hang);
            }
            // ngan cach cac hang (ty, trieu, nghin...) bang dau phay
            return kq.join(", ").replace(/\s+/g, " ").trim();
        }

        if (so === null || so === undefined || so === "") return "";
        var x = Number(String(so).replace(/[\s.,](?=\d{3}(\D|$))/g, ""));
        if (isNaN(x)) return "Không phải số";
        var am = x < 0;
        x = Math.abs(x);
        var parts = x.toFixed(2).split(".");
        var chu = docSoNguyen(Number(parts[0]));
        var le = parts[1].replace(/0+$/, "");
        if (le.length > 0) {
            chu += " phẩy " + (le.charAt(0) === "0" ? "không " + CHU_SO[Number(le.charAt(1))] : docSoNguyen(Number(le)));
        }
        if (am) chu = "âm " + chu;
        chu += " đồng./.";
        return chu.charAt(0).toUpperCase() + chu.slice(1);
    }

    Api.AddCustomFunction(VND);
})();
