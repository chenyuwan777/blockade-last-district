'use strict';
const sidebar={
  available:false,
  fromSidebar:false,
  check(){
    if(tt.checkScene&&tt.navigateToScene){
      tt.checkScene({scene:'sidebar',success:r=>{sidebar.available=r.isExist===true;}});
    }
  },
  visit(fail){tt.navigateToScene({scene:'sidebar',fail});}
};
require('./lib/mini.js')(tt,sidebar);
